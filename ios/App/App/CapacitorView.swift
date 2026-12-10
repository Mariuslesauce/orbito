import SwiftUI
import Capacitor
import GameKit
import LinkPresentation

public struct CapacitorView: UIViewControllerRepresentable {
    public func makeUIViewController(context: Context) -> CAPBridgeViewController {
        OrbitoBridgeViewController()
    }

    public func updateUIViewController(_ vc: CAPBridgeViewController, context: Context) {}
}

// Enregistre le petit module natif d'Orbito (Game Center + partage avec image) auprès de Capacitor.
class OrbitoBridgeViewController: CAPBridgeViewController {
    override func capacitorDidLoad() {
        bridge?.registerPluginInstance(OrbitoNativePlugin())
    }
}

// Côté jeu (JavaScript) : window.Capacitor.Plugins.OrbitoNative
@objc(OrbitoNativePlugin)
public class OrbitoNativePlugin: CAPPlugin, CAPBridgedPlugin, GKGameCenterControllerDelegate {
    public let identifier = "OrbitoNativePlugin"
    public let jsName = "OrbitoNative"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "signIn", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "submitScore", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "showLeaderboard", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "topScore", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "shareImage", returnType: CAPPluginReturnPromise)
    ]

    private var signInCall: CAPPluginCall?

    private func topController() -> UIViewController? {
        var vc = bridge?.viewController
        while let p = vc?.presentedViewController { vc = p }
        return vc
    }

    // ===== GAME CENTER =====

    // Connexion : si le joueur n'est pas connecté, iOS affiche la fenêtre Game Center.
    @objc func signIn(_ call: CAPPluginCall) {
        let player = GKLocalPlayer.local
        if player.isAuthenticated {
            call.resolve(["authenticated": true, "name": player.displayName])
            return
        }
        call.keepAlive = true
        signInCall = call
        DispatchQueue.main.async {
            player.authenticateHandler = { [weak self] viewController, _ in
                guard let self = self else { return }
                if let vc = viewController {
                    self.topController()?.present(vc, animated: true)
                    return
                }
                let p = GKLocalPlayer.local
                if let c = self.signInCall {
                    c.resolve(["authenticated": p.isAuthenticated, "name": p.isAuthenticated ? p.displayName : ""])
                    c.keepAlive = false
                    self.bridge?.releaseCall(c)
                    self.signInCall = nil
                }
                if p.isAuthenticated {
                    self.notifyListeners("signedIn", data: ["name": p.displayName])
                }
            }
        }
    }

    @objc func submitScore(_ call: CAPPluginCall) {
        guard GKLocalPlayer.local.isAuthenticated else { call.reject("Pas connecté à Game Center"); return }
        guard let ids = call.getArray("leaderboardIds", String.self), !ids.isEmpty else { call.reject("leaderboardIds manquant"); return }
        let score = call.getInt("score") ?? 0
        GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local, leaderboardIDs: ids) { error in
            if let error = error { call.reject(error.localizedDescription) } else { call.resolve() }
        }
    }

    // Meilleur score mondial d'un classement (pour le défi du jour : le score à battre).
    @objc func topScore(_ call: CAPPluginCall) {
        guard GKLocalPlayer.local.isAuthenticated else { call.reject("Pas connecté à Game Center"); return }
        guard let id = call.getString("leaderboardId") else { call.reject("leaderboardId manquant"); return }
        GKLeaderboard.loadLeaderboards(IDs: [id]) { boards, error in
            guard let board = boards?.first, error == nil else { call.reject(error?.localizedDescription ?? "Classement introuvable"); return }
            board.loadEntries(for: .global, timeScope: .allTime, range: NSRange(location: 1, length: 1)) { local, entries, total, error in
                if let error = error { call.reject(error.localizedDescription); return }
                var res: [String: Any] = ["players": total]
                if let top = entries?.first { res["score"] = top.score; res["name"] = top.player.displayName }
                if let me = local { res["mine"] = me.score; res["rank"] = me.rank }
                call.resolve(res)
            }
        }
    }

    @objc func showLeaderboard(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            let vc: GKGameCenterViewController
            if let id = call.getString("leaderboardId"), !id.isEmpty {
                vc = GKGameCenterViewController(leaderboardID: id, playerScope: .global, timeScope: .allTime)
            } else {
                vc = GKGameCenterViewController(state: .leaderboards)
            }
            vc.gameCenterDelegate = self
            self.topController()?.present(vc, animated: true)
            call.resolve()
        }
    }

    public func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        gameCenterViewController.dismiss(animated: true)
    }

    // ===== PARTAGE =====
    // Ouvre la feuille de partage d'iOS (WhatsApp, Messages, Instagram, Snapchat, Mail, enregistrer l'image...)
    // avec la vignette du score et un petit texte.
    @objc func shareImage(_ call: CAPPluginCall) {
        guard var b64 = call.getString("image") else { call.reject("image manquante"); return }
        if let comma = b64.firstIndex(of: ",") { b64 = String(b64[b64.index(after: comma)...]) }
        guard let data = Data(base64Encoded: b64), let image = UIImage(data: data) else { call.reject("image illisible"); return }
        let text = call.getString("text") ?? ""
        let title = call.getString("title") ?? "Orbito"
        // Fichier PNG temporaire : certaines apps préfèrent un vrai fichier image
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Orbito-score.png")
        try? data.write(to: url)
        DispatchQueue.main.async {
            var items: [Any] = [OrbitoImageItem(image: image, fileURL: url, title: title)]
            if !text.isEmpty { items.append(text) }
            let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
            sheet.completionWithItemsHandler = { type, completed, _, _ in
                call.resolve(["completed": completed, "activityType": type?.rawValue ?? ""])
            }
            guard let presenter = self.topController() else { call.reject("Pas d'écran"); return }
            if let pop = sheet.popoverPresentationController {
                pop.sourceView = presenter.view
                pop.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 0, height: 0)
                pop.permittedArrowDirections = []
            }
            presenter.present(sheet, animated: true)
        }
    }
}

// L'image partagée, avec un aperçu joli en haut de la feuille de partage (vignette + titre).
class OrbitoImageItem: NSObject, UIActivityItemSource {
    let image: UIImage
    let fileURL: URL
    let title: String
    init(image: UIImage, fileURL: URL, title: String) { self.image = image; self.fileURL = fileURL; self.title = title }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any { image }

    func activityViewController(_ activityViewController: UIActivityViewController, itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
        FileManager.default.fileExists(atPath: fileURL.path) ? fileURL : image
    }

    func activityViewControllerLinkMetadata(_ activityViewController: UIActivityViewController) -> LPLinkMetadata? {
        let meta = LPLinkMetadata()
        meta.title = title
        let provider = NSItemProvider(object: image)
        meta.imageProvider = provider
        meta.iconProvider = provider
        return meta
    }
}
