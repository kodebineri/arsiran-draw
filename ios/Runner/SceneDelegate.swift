import Flutter
import UIKit

final class DragDropBridge: NSObject, UIDropInteractionDelegate {
  static let shared = DragDropBridge()

  var channel: FlutterMethodChannel?

  private weak var targetView: UIView?
  private let supportedTypeIdentifiers = [
    "public.image",
    "public.svg-image",
    "com.adobe.pdf",
    "com.adobe.illustrator",
    "com.adobe.eps",
    "com.adobe.photoshop",
    "public.postscript",
  ]
  private let supportedExtensions = [
    ".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".psd",
    ".svg", ".pdf", ".ai", ".eps",
  ]

  func attach(to view: UIView) {
    targetView = view
    if view.interactions.contains(where: { $0 is UIDropInteraction }) {
      return
    }
    view.addInteraction(UIDropInteraction(delegate: self))
  }

  private func supportedTypeIdentifier(for provider: NSItemProvider) -> String? {
    for supported in supportedTypeIdentifiers {
      if provider.hasItemConformingToTypeIdentifier(supported) {
        return provider.registeredTypeIdentifiers.first ?? supported
      }
    }
    return nil
  }

  private func isSupportedProvider(_ provider: NSItemProvider) -> Bool {
    if supportedTypeIdentifier(for: provider) != nil {
      return true
    }
    if let name = provider.suggestedName?.lowercased() {
      return supportedExtensions.contains(where: { name.hasSuffix($0) })
    }
    return false
  }

  func dropInteraction(
    _ interaction: UIDropInteraction,
    canHandle session: UIDropSession
  ) -> Bool {
    return session.items.contains { isSupportedProvider($0.itemProvider) }
  }

  func dropInteraction(
    _ interaction: UIDropInteraction,
    sessionDidEnter session: UIDropSession
  ) {
    sendHover(session)
  }

  func dropInteraction(
    _ interaction: UIDropInteraction,
    sessionDidUpdate session: UIDropSession
  ) -> UIDropProposal {
    sendHover(session)
    return UIDropProposal(operation: .copy)
  }

  func dropInteraction(
    _ interaction: UIDropInteraction,
    sessionDidExit session: UIDropSession
  ) {
    sendLeave()
  }

  private func sendHover(_ session: UIDropSession) {
    guard let view = targetView else { return }
    send(type: "hover", point: session.location(in: view), paths: nil)
  }

  private func sendLeave() {
    send(type: "leave", point: .zero, paths: nil)
  }

  private func send(type: String, point: CGPoint, paths: [String]?) {
    var args: [String: Any] = [
      "type": type,
      "x": Double(point.x),
      "y": Double(point.y),
    ]
    if let paths = paths {
      args["paths"] = paths
    }
    DispatchQueue.main.async { [weak self] in
      self?.channel?.invokeMethod("dragEvent", arguments: args)
    }
  }

  func dropInteraction(
    _ interaction: UIDropInteraction,
    performDrop session: UIDropSession
  ) {
    guard let view = targetView else { return }
    let point = session.location(in: view)
    let items = session.items
    let group = DispatchGroup()
    let queue = DispatchQueue(label: "com.kodebineri.arsiran.draw.dragdrop")
    var paths = [String?](repeating: nil, count: items.count)

    for (index, item) in items.enumerated() {
      let provider = item.itemProvider
      guard let typeIdentifier =
        supportedTypeIdentifier(for: provider) ??
        provider.registeredTypeIdentifiers.first
      else { continue }
      group.enter()
      provider.loadFileRepresentation(forTypeIdentifier: typeIdentifier) { url, error in
        defer { group.leave() }
        guard let url = url, error == nil else { return }
        do {
          let fileManager = FileManager.default
          let cacheRoot = try fileManager.url(
            for: .cachesDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
          )
          let dropDir = cacheRoot
            .appendingPathComponent("drag_drop", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
          try fileManager.createDirectory(at: dropDir, withIntermediateDirectories: true)
          let destination = dropDir.appendingPathComponent(url.lastPathComponent)
          try fileManager.copyItem(at: url, to: destination)
          queue.sync {
            paths[index] = destination.path
          }
        } catch {
          // Skip files that cannot be copied into the app cache.
        }
      }
    }

    group.notify(queue: DispatchQueue.main) { [weak self] in
      let droppedPaths = paths.compactMap { $0 }
      self?.send(type: "drop", point: point, paths: droppedPaths)
    }
  }
}

class SceneDelegate: FlutterSceneDelegate {
}
