import SwiftUI
import UIKit

/// System share sheet (save to Files, AirDrop, send to yourself…).
struct ActivityView: UIViewControllerRepresentable {
    let url: URL
    var onComplete: (Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        vc.completionWithItemsHandler = { _, completed, _, _ in onComplete(completed) }
        return vc
    }

    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
