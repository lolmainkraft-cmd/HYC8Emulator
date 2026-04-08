import SwiftUI

struct ContentView: View {
    @StateObject private var ble = BLEPeripheralManager()

    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                // Status card
                VStack(spacing: 8) {
                    Image(systemName: ble.isAdvertising ? "antenna.radiowaves.left.and.right" : "antenna.radiowaves.left.and.right.slash")
                        .font(.system(size: 48))
                        .foregroundColor(ble.isAdvertising ? .green : .gray)
                    Text(ble.statusText)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                }
                .padding()
                .frame(maxWidth: .infinity)
                .background(Color(.systemGray6))
                .cornerRadius(12)
                .padding(.horizontal)

                // Info
                VStack(alignment: .leading, spacing: 4) {
                    Text("Emulando: HY-C8 BLE").font(.caption).foregroundColor(.secondary)
                    Text("Servicio: AE00 | W: AE01 | N: AE02").font(.caption).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)

                // Log
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 2) {
                            ForEach(Array(ble.logLines.enumerated()), id: \.offset) { i, line in
                                Text(line)
                                    .font(.system(size: 11, design: .monospaced))
                                    .id(i)
                            }
                        }
                        .padding(.horizontal)
                    }
                    .onChange(of: ble.logLines.count) { _ in
                        withAnimation {
                            proxy.scrollTo(ble.logLines.count - 1, anchor: .bottom)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .background(Color.black.opacity(0.05))
                .cornerRadius(8)
                .padding(.horizontal)

                // Stop button
                if ble.isAdvertising {
                    Button("Detener") { ble.stopAdvertising() }
                        .buttonStyle(.borderedProminent)
                        .tint(.red)
                }
            }
            .navigationTitle("HY-C8 Emulator")
            .padding(.vertical)
        }
        .navigationViewStyle(.stack)
    }
}
