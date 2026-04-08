import CoreBluetooth
import Foundation

// Jieli SDK UUIDs
let JL_SERVICE_UUID    = CBUUID(string: "0000AE00-0000-1000-8000-00805F9B34FB")
let JL_WRITE_UUID      = CBUUID(string: "0000AE01-0000-1000-8000-00805F9B34FB")
let JL_NOTIFY_UUID     = CBUUID(string: "0000AE02-0000-1000-8000-00805F9B34FB")

// HY-C8 advertisement names (the app scans for any of these)
let DEVICE_NAME = "HY-C8 BLE"

class BLEPeripheralManager: NSObject, ObservableObject, CBPeripheralManagerDelegate {

    private var peripheralManager: CBPeripheralManager!
    private var notifyCharacteristic: CBMutableCharacteristic?
    private var connectedCentrals: [CBCentral] = []

    @Published var statusText = "Iniciando Bluetooth..."
    @Published var logLines: [String] = []
    @Published var isAdvertising = false

    override init() {
        super.init()
        peripheralManager = CBPeripheralManager(delegate: self, queue: nil)
    }

    // MARK: - CBPeripheralManagerDelegate

    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        switch peripheral.state {
        case .poweredOn:
            statusText = "Bluetooth listo. Configurando servicio..."
            setupService()
        case .poweredOff:
            statusText = "Bluetooth apagado"
            isAdvertising = false
        case .unsupported:
            statusText = "BLE no soportado en este dispositivo"
        case .unauthorized:
            statusText = "Sin permiso para BLE"
        default:
            statusText = "Estado BT: \(peripheral.state.rawValue)"
        }
    }

    private func setupService() {
        // Characteristic AE02: NOTIFY (phone reads from us)
        let notifyChar = CBMutableCharacteristic(
            type: JL_NOTIFY_UUID,
            properties: [.notify, .read],
            value: nil,
            permissions: [.readable]
        )
        notifyCharacteristic = notifyChar

        // Characteristic AE01: WRITE (phone writes commands to us)
        let writeChar = CBMutableCharacteristic(
            type: JL_WRITE_UUID,
            properties: [.write, .writeWithoutResponse],
            value: nil,
            permissions: [.writeable]
        )

        // Service AE00
        let service = CBMutableService(type: JL_SERVICE_UUID, primary: true)
        service.characteristics = [writeChar, notifyChar]

        peripheralManager.add(service)
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        if let e = error {
            statusText = "Error añadiendo servicio: \(e.localizedDescription)"
            return
        }
        startAdvertising()
    }

    private func startAdvertising() {
        let advertisementData: [String: Any] = [
            CBAdvertisementDataLocalNameKey: DEVICE_NAME,
            CBAdvertisementDataServiceUUIDsKey: [JL_SERVICE_UUID]
        ]
        peripheralManager.startAdvertising(advertisementData)
        statusText = "Anunciando como '\(DEVICE_NAME)'..."
        isAdvertising = true
    }

    func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: Error?) {
        if let e = error {
            log("Error advertising: \(e.localizedDescription)")
            isAdvertising = false
        } else {
            log("✅ Anunciando como HY-C8 BLE — esperando conexión del iPhone...")
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didSubscribeTo characteristic: CBCharacteristic) {
        log("📱 iPhone suscrito a notificaciones (AE02)")
        if !connectedCentrals.contains(where: { $0.identifier == central.identifier }) {
            connectedCentrals.append(central)
        }
        statusText = "✅ iPhone conectado"
        // Send initial response to simulate device ready
        sendNotification(Data([0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]))
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didUnsubscribeFrom characteristic: CBCharacteristic) {
        log("📵 iPhone desconectado de AE02")
        connectedCentrals.removeAll { $0.identifier == central.identifier }
        statusText = isAdvertising ? "Esperando conexión..." : "Sin conexión"
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        for request in requests {
            let data = request.value ?? Data()
            let hex = data.map { String(format: "%02X", $0) }.joined(separator: " ")
            log("⬇️ iPhone envía: \(hex)")

            // Respond to write request
            if request.characteristic.properties.contains(.write) {
                peripheral.respond(to: request, withResult: .success)
            }

            // Echo back a simple ACK on AE02
            let ack = buildAck(for: data)
            sendNotification(ack)
        }
    }

    // MARK: - Helpers

    private func sendNotification(_ data: Data) {
        guard let char = notifyCharacteristic, !connectedCentrals.isEmpty else { return }
        let sent = peripheralManager.updateValue(data, for: char, onSubscribedCentrals: nil)
        let hex = data.map { String(format: "%02X", $0) }.joined(separator: " ")
        log("⬆️ Enviamos: \(hex) [\(sent ? "ok" : "queue")]")
    }

    /// Build a minimal Jieli RCSP ACK response
    /// Format: opcode(1) + flags(1) + length(2) + data(n)
    private func buildAck(for received: Data) -> Data {
        guard received.count >= 1 else { return Data([0x01, 0x00, 0x00, 0x00]) }
        let opcode = received[0]
        // Simple ACK: same opcode | 0x80 (response bit), success
        return Data([opcode | 0x80, 0x00, 0x00, 0x00])
    }

    func log(_ msg: String) {
        let time = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        DispatchQueue.main.async {
            self.logLines.append("[\(time)] \(msg)")
            if self.logLines.count > 100 { self.logLines.removeFirst() }
        }
    }

    func stopAdvertising() {
        peripheralManager.stopAdvertising()
        isAdvertising = false
        statusText = "Anuncio detenido"
    }
}
