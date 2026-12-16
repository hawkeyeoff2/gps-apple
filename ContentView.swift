
import SwiftUI
import Network
import UIKit

// MARK: - DONNÉES ETS2

struct TelemetryPacket: Decodable {
    let connected: Bool?
    let game: String?
    let speed_kmh: Double?
    let heading_deg: Double?
    let navigation_distance_m: Double?
    let speed_limit_kmh: Double?
    let destination: String?
    let source: String?
    let truck: String?
    let x: Double?
    let z: Double?
    let received_at: String?
}

// MARK: - RÉCEPTION UDP

final class TelemetryReceiver: ObservableObject {
    @Published var packet: TelemetryPacket?
    @Published var status = "En attente du PC…"

    private var listener: NWListener?

    func start() {
        guard listener == nil else { return }

        do {
            let nw = try NWListener(
                using: .udp,
                on: NWEndpoint.Port(rawValue: 39000)!
            )

            nw.stateUpdateHandler = { [weak self] state in
                DispatchQueue.main.async {
                    switch state {
                    case .ready:
                        self?.status = "En écoute sur le port 39000"
                    case .failed(let error):
                        self?.status = "Erreur réseau : \(error.localizedDescription)"
                    case .cancelled:
                        self?.status = "Arrêté"
                    default:
                        break
                    }
                }
            }

            nw.newConnectionHandler = { [weak self] connection in
                connection.start(queue: .global(qos: .userInitiated))
                self?.receive(on: connection)
            }

            listener = nw
            nw.start(queue: .global(qos: .userInitiated))

        } catch {
            status = "Impossible de démarrer : \(error.localizedDescription)"
        }
    }

    private func receive(on connection: NWConnection) {
        connection.receiveMessage { [weak self] data, _, _, error in

            if let data = data,
               let decoded = try? JSONDecoder().decode(
                    TelemetryPacket.self,
                    from: data
               ) {
                DispatchQueue.main.async {
                    self?.packet = decoded
                    self?.status = decoded.connected == true
                        ? "Connecté à ETS2"
                        : "PC connecté, jeu non détecté"
                }
            }

            if error == nil {
                self?.receive(on: connection)
            }
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
    }
}

// MARK: - LOGO POCKET TRUCK GPS

struct PocketTruckLogo: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.035, green: 0.075, blue: 0.14),
                            Color(red: 0.02, green: 0.20, blue: 0.29)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .stroke(Color.cyan.opacity(0.20), lineWidth: 7)
                .frame(width: 94, height: 94)

            Circle()
                .stroke(Color.cyan.opacity(0.8), lineWidth: 2)
                .frame(width: 76, height: 76)

            Image(systemName: "steeringwheel")
                .font(.system(size: 48, weight: .medium))
                .foregroundColor(.white)

            Image(systemName: "location.north.circle.fill")
                .font(.system(size: 25, weight: .bold))
                .foregroundColor(.cyan)
                .offset(x: 34, y: -34)

            Image(systemName: "sparkle")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.cyan.opacity(0.8))
                .offset(x: -43, y: 34)
        }
        .frame(width: 116, height: 116)
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(Color.cyan.opacity(0.25), lineWidth: 1)
        )
        .shadow(color: .cyan.opacity(0.18), radius: 14)
    }
}

// MARK: - APPLICATION

struct ContentView: View {

    @StateObject private var receiver = TelemetryReceiver()

    private var p: TelemetryPacket? {
        receiver.packet
    }

    private var distanceText: String {
        guard let metres = p?.navigation_distance_m,
              metres >= 0 else {
            return "—"
        }

        if metres >= 1000 {
            return String(format: "%.1f km", metres / 1000)
        }

        return "\(Int(metres)) m"
    }

    private var speedText: String {
        guard let speed = p?.speed_kmh else {
            return "--"
        }

        return "\(Int(speed.rounded()))"
    }

    var body: some View {

        ZStack {
            Color(
                red: 0.055,
                green: 0.075,
                blue: 0.10
            )
            .ignoresSafeArea()

            VStack(spacing: 14) {

                // LOGO ET IDENTITÉ

                HStack(spacing: 14) {

                    PocketTruckLogo()
                        .frame(width: 76, height: 76)

                    VStack(alignment: .leading, spacing: 5) {

                        Text("POCKET")
                            .font(.system(size: 23, weight: .black))
                            .tracking(2)
                            .foregroundColor(.white)

                        Text("TRUCK GPS")
                            .font(.system(size: 16, weight: .bold))
                            .tracking(3)
                            .foregroundColor(.cyan)

                        Text("EURO TRUCK SIMULATOR 2")
                            .font(.system(size: 9, weight: .semibold))
                            .tracking(1)
                            .foregroundColor(.white.opacity(0.55))
                    }

                    Spacer()

                    VStack(spacing: 5) {
                        Circle()
                            .fill(
                                p?.connected == true
                                    ? Color.green
                                    : Color.orange
                            )
                            .frame(width: 11, height: 11)

                        Text(p?.connected == true ? "LIVE" : "OFFLINE")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white)
                    }
                }

                // NOM DU JEU

                Text(p?.game?.uppercased() ?? "EURO TRUCK SIMULATOR 2")
                    .font(.caption.bold())
                    .tracking(1)
                    .foregroundColor(.cyan)
                    .frame(maxWidth: .infinity, alignment: .leading)

                // CARTE GPS SCHÉMATIQUE

                ZStack {
                    RoundedRectangle(cornerRadius: 18)
                        .fill(
                            Color(
                                red: 0.10,
                                green: 0.14,
                                blue: 0.17
                            )
                        )

                    Path { path in
                        path.move(to: CGPoint(x: 0, y: 170))
                        path.addCurve(
                            to: CGPoint(x: 420, y: 35),
                            control1: CGPoint(x: 120, y: 80),
                            control2: CGPoint(x: 260, y: 240)
                        )

                        path.move(to: CGPoint(x: 20, y: 20))
                        path.addCurve(
                            to: CGPoint(x: 390, y: 190),
                            control1: CGPoint(x: 150, y: 160),
                            control2: CGPoint(x: 230, y: 30)
                        )

                        path.move(to: CGPoint(x: 200, y: 0))
                        path.addLine(to: CGPoint(x: 200, y: 240))
                    }
                    .stroke(
                        Color.gray.opacity(0.35),
                        style: StrokeStyle(
                            lineWidth: 13,
                            lineCap: .round
                        )
                    )

                    Path { path in
                        path.move(to: CGPoint(x: 0, y: 170))
                        path.addCurve(
                            to: CGPoint(x: 420, y: 35),
                            control1: CGPoint(x: 120, y: 80),
                            control2: CGPoint(x: 260, y: 240)
                        )
                    }
                    .stroke(
                        Color.cyan,
                        style: StrokeStyle(
                            lineWidth: 4,
                            lineCap: .round,
                            dash: [8, 5]
                        )
                    )

                    Image(systemName: "arrowtriangle.up.fill")
                        .font(.system(size: 34))
                        .foregroundColor(.white)
                        .rotationEffect(
                            .degrees(p?.heading_deg ?? 0)
                        )
                        .shadow(
                            color: .black.opacity(0.6),
                            radius: 5
                        )

                    VStack {
                        Spacer()

                        HStack {
                            Label(
                                "Schéma GPS",
                                systemImage: "map"
                            )
                            .font(.caption.bold())
                            .foregroundColor(.white.opacity(0.8))

                            Spacer()

                            Text("Carte réelle à intégrer")
                                .font(.caption2)
                                .foregroundColor(.white.opacity(0.65))
                        }
                        .padding(12)
                    }
                }
                .frame(height: 235)
                .clipShape(RoundedRectangle(cornerRadius: 18))

                // INDICATEURS

                HStack(spacing: 10) {

                    metric(
                        title: "VITESSE",
                        value: speedText,
                        unit: "km/h"
                    )

                    metric(
                        title: "DISTANCE",
                        value: distanceText,
                        unit: "restante"
                    )

                    metric(
                        title: "LIMITE",
                        value: p?.speed_limit_kmh.map {
                            "\(Int($0))"
                        } ?? "—",
                        unit: "km/h"
                    )
                }

                // DESTINATION

                VStack(alignment: .leading, spacing: 8) {

                    HStack {
                        Image(systemName: "location.fill")
                            .foregroundColor(.cyan)

                        Text("PROCHAINE DESTINATION")
                            .font(.caption.bold())
                            .foregroundColor(.cyan)
                    }

                    Text(
                        p?.destination ??
                        "En attente des données de livraison"
                    )
                    .font(.title3.bold())
                    .foregroundColor(.white)

                    if let source = p?.source,
                       !source.isEmpty {
                        Text("Départ : \(source)")
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.65))
                    }

                    if let truck = p?.truck,
                       !truck.isEmpty {
                        Text(truck)
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.55))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(Color.white.opacity(0.07))
                .clipShape(RoundedRectangle(cornerRadius: 16))

                Spacer(minLength: 0)

                // CONNEXION

                HStack(spacing: 8) {
                    Circle()
                        .fill(
                            p?.connected == true
                                ? Color.green
                                : Color.orange
                        )
                        .frame(width: 7, height: 7)

                    Text(receiver.status)
                        .font(.footnote)
                        .foregroundColor(.white.opacity(0.7))
                }

                Text("PC et iPhone sur le même Wi-Fi • UDP 39000")
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.4))
            }
            .padding()
        }

        // EMPÊCHER LA MISE EN VEILLE

        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            receiver.start()
        }

        // RÉTABLIR LA VEILLE EN QUITTANT L'ÉCRAN

        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            receiver.stop()
        }
    }

    // MARK: - CARTES DES INDICATEURS

    private func metric(
        title: String,
        value: String,
        unit: String
    ) -> some View {

        VStack(spacing: 5) {

            Text(title)
                .font(.caption2.bold())
                .foregroundColor(.cyan)

            Text(value)
                .font(
                    .system(
                        size: 27,
                        weight: .bold,
                        design: .rounded
                    )
                )
                .foregroundColor(.white)

            Text(unit)
                .font(.caption2)
                .foregroundColor(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color.white.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
