import SwiftUI
// README screenshots: Kueri --shots <sqlite file> <out dir>
// The app draws its own windows into PNGs (cacheDisplay), so no Screen Recording permission is
// needed and every release gets the same four pictures from the same sample database.
@MainActor func shots(_ path: String, out: String) {
    let outDir = URL(fileURLWithPath: out)
    try! FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
    func pause(_ s: TimeInterval) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    func until(_ cond: () -> Bool) { let end = Date().addingTimeInterval(10); while !cond() && Date() < end { pause(0.02) } }
    func png(_ view: NSView, _ name: String) {
        view.layoutSubtreeIfNeeded()
        // Always 2x, whichever display the window landed on.
        let b = view.bounds
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(b.width) * 2, pixelsHigh: Int(b.height) * 2, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = b.size
        view.cacheDisplay(in: b, to: rep)
        try! rep.representation(using: .png, properties: [:])!.write(to: outDir.appendingPathComponent(name))
        print("wrote", name, Int(rep.pixelsWide), "x", Int(rep.pixelsHigh))
    }
    func dark(_ on: Bool) { NSApplication.shared.appearance = NSAppearance(named: on ? .darkAqua : .aqua) }

    var opened: Session?
    Task { do { opened = try await Session.open(Conn(name: "coffee-shop", kind: .sqlite, path: path)) } catch { print("open failed:", error) } }
    until { opened != nil }
    guard let session = opened else { exit(1) }
    func idle() { until { !session.busy }; pause(0.3) }

    dark(true)
    let hc = NSHostingController(rootView: WorkspaceView(session: session, close: {}))
    hc.sceneBridgingOptions = [.toolbars, .title]
    let win = NSWindow(contentViewController: hc)
    win.setFrame(NSRect(x: 0, y: 0, width: 1440, height: 875), display: true)
    win.orderFront(nil)
    pause(1)
    // The whole window frame (title bar and traffic lights included), not just the content view.
    let frame = win.contentView!.superview!

    session.sql = """
        SELECT o.id, c.name AS customer, c.city, o.status, o.total, o.shipping, o.placed_at
        FROM orders o JOIN customers c ON c.id = o.customer_id
        WHERE o.status IN ('shipped', 'delivered')
        ORDER BY o.placed_at DESC
        """
    session.run(); idle()
    session.selectedRow = 2 // a row near the top, so the tint is in the picture
    pause(0.5)
    png(frame, "grid-dark.png")
    dark(false); pause(0.5)
    png(frame, "grid-light.png")

    // The diagram fills the window: the Details panel is hidden for this one picture, and the
    // user's own setting is put back afterwards.
    dark(true)
    let defaults = UserDefaults.standard, savedDetails = defaults.object(forKey: "showDetails")
    defaults.set(false, forKey: "showDetails")
    session.showDiagram("")
    until { session.diagram != nil }; pause(1)
    png(frame, "diagram-dark.png")
    defaults.set(savedDetails, forKey: "showDetails")

    // Table details with staged edits: one column renamed, one new row that still needs a name.
    var draft = TableDraft(table: "products")
    let structure = try? awaitResult { try await session.onQueue { try $0.structure("products") } }
    if let s = structure, let nameCol = s.columns.firstIndex(of: "column_name"),
       let attrs = s.rows.firstIndex(where: { $0[nameCol] == "attributes" }) {
        draft.columnEdits[attrs] = [nameCol: "attributes_json"]
    }
    draft.newColumns = 1
    let panel = DiagramTableInfo(name: "products", session: session,
                                 load: { t in try? await session.onQueue { try $0.structure(t) } },
                                 draft: .constant(draft)) { _ in }
        .background(Color(nsColor: .textBackgroundColor)) // as in the Details panel
    let dc = NSHostingController(rootView: panel)
    let dw = NSWindow(contentViewController: dc)
    dw.appearance = NSAppearance(named: .darkAqua)
    dw.setContentSize(NSSize(width: 600, height: 455)); dw.orderFront(nil)
    pause(1.5)
    png(dc.view, "details-dark.png")
}

/// Runs an async job to completion on the main run loop (same trick as the bench).
@MainActor private func awaitResult<T>(_ f: @escaping () async throws -> T) throws -> T {
    var result: Result<T, Error>?
    Task { do { result = .success(try await f()) } catch { result = .failure(error) } }
    let end = Date().addingTimeInterval(10)
    while result == nil && Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
    guard let result else { throw DBError("timed out") }
    return try result.get()
}
