import Foundation
import Testing
@testable import NotchCommandCenter

@Suite("Bluetooth status parsing")
struct BluetoothStatusProviderTests {
    @Test("counts devices listed under device_connected on current macOS")
    func countsCurrentFormat() {
        let json = """
        {"SPBluetoothDataType":[{
          "controller_properties":{"controller_state":"attrib_on"},
          "device_connected":[{"Earbuds":{"device_minorType":"Headphones"}},{"Mouse":{"device_minorType":"Mouse"}}],
          "device_not_connected":[{"Speaker":{"device_minorType":"Speaker"}}]
        }]}
        """
        #expect(BluetoothStatusProvider.connectedDeviceCount(from: Data(json.utf8)) == 2)
    }

    @Test("counts devices flagged connected on older macOS")
    func countsLegacyFormat() {
        let json = """
        {"SPBluetoothDataType":[{"devices":[
          {"Earbuds":{"device_connected":"attrib_Yes"}},
          {"Speaker":{"device_connected":"attrib_No"}}
        ]}]}
        """
        #expect(BluetoothStatusProvider.connectedDeviceCount(from: Data(json.utf8)) == 1)
    }

    @Test("no connected devices and unreadable output count as zero")
    func countsNothing() {
        #expect(BluetoothStatusProvider.connectedDeviceCount(from: Data(#"{"SPBluetoothDataType":[{"device_not_connected":[]}]}"#.utf8)) == 0)
        #expect(BluetoothStatusProvider.connectedDeviceCount(from: Data("not json".utf8)) == 0)
    }
}
