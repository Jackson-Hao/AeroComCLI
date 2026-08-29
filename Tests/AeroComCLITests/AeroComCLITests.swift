import XCTest
@testable import AeroComCore

final class AeroComCLITests: XCTestCase {
    func testHexRoundTrip() {
        let data = Data([0x48, 0x65, 0x6C, 0x6C, 0x6F])
        XCTAssertEqual(HexCoding.dataToHex(data), "48 65 6C 6C 6F")
        XCTAssertEqual(HexCoding.hexToData("48 65:6c-6C_6f"), data)
        XCTAssertNil(HexCoding.hexToData("xyz"))
        XCTAssertNil(HexCoding.hexToData("ABC"))
    }

    func testEncodePayload() {
        let ascii = HexCoding.encodePayload("AT", mode: .ascii, lineEnding: .crlf)
        XCTAssertEqual(ascii, .success(Data("AT\r\n".utf8)))
        let hex = HexCoding.encodePayload("41 54", mode: .hex, lineEnding: .none)
        XCTAssertEqual(hex, .success(Data([0x41, 0x54])))
        XCTAssertEqual(HexCoding.encodePayload("GG", mode: .hex, lineEnding: .none), .failure(.invalidHex))
    }

    func testBaudPacer() {
        var pacer = BytePacer(now: 0)
        pacer.enqueue(Data(repeating: 0x41, count: 10))
        let first = pacer.popReady(now: 1.0, baud: 10, bitsPerByte: 10, enabled: true)
        XCTAssertEqual(first.count, 1)
        let rest = pacer.popReady(now: 11.0, baud: 10, bitsPerByte: 10, enabled: true)
        XCTAssertEqual(rest.count, 9)
        XCTAssertEqual(pacer.queuedCount, 0)
    }

    func testPacerDisabledFlushesAll() {
        var pacer = BytePacer(now: 0)
        pacer.enqueue(Data(repeating: 1, count: 8))
        let all = pacer.popReady(now: 0, baud: 1, bitsPerByte: 10, enabled: false)
        XCTAssertEqual(all.count, 8)
    }

    func testConfigCycleBaud() {
        var config = SerialConfig(baud: 115200)
        XCTAssertEqual(config.cyclingBaud(offset: 1), 230400)
        config.baud = 9600
        XCTAssertEqual(config.cyclingBaud(offset: -1), 4800)
        XCTAssertEqual(config.lineSpec, "8N1")
        XCTAssertEqual(config.bitsPerByte, 10)
        config.parity = .even
        config.stopBits = .two
        XCTAssertEqual(config.bitsPerByte, 12)
    }

    func testParseVirtualOptions() throws {
        let options = try CLIOptions.parse([
            "--baud", "9600", "--bits", "7", "--parity", "even",
            "--stop", "2", "--flow", "xonxoff", "--eol", "lf",
            "--hex", "--loopback", "virtual"
        ])
        XCTAssertEqual(options.command, .virtual)
        XCTAssertEqual(options.config.baud, 9600)
        XCTAssertEqual(options.config.dataBits, .seven)
        XCTAssertEqual(options.config.parity, .even)
        XCTAssertEqual(options.config.stopBits, .two)
        XCTAssertEqual(options.config.flowControl, .xonxoff)
        XCTAssertEqual(options.config.lineEnding, .lf)
        XCTAssertEqual(options.config.payloadMode, .hex)
        XCTAssertTrue(options.config.loopback)
    }

    func testParseOpenAndList() throws {
        let open = try CLIOptions.parse(["open", "/dev/cu.usbserial"])
        XCTAssertEqual(open.command, .open(path: "/dev/cu.usbserial"))
        let list = try CLIOptions.parse(["list"])
        XCTAssertEqual(list.command, .list)
        let help = try CLIOptions.parse(["--help"])
        XCTAssertEqual(help.command, .help)
    }

    func testDisplayWidthCJK() {
        XCTAssertEqual(DisplayWidth.of("abc"), 3)
        XCTAssertEqual(DisplayWidth.of("串口"), 4)
        XCTAssertEqual(DisplayWidth.prefix("串口测试", maxWidth: 4), "串口")
        XCTAssertEqual(DisplayWidth.wrap("abcdef", width: 3), ["abc", "def"])
    }

    func testVirtualPortOpensAndEchoes() throws {
        let port = try VirtualSerialPort(config: .default)
        defer { port.close() }
        XCTAssertTrue(URL(fileURLWithPath: port.displayPath).lastPathComponent.hasPrefix("ttyMock"))
        try port.apply(SerialConfig(baud: 9600, dataBits: .seven, parity: .even))
        let slave = try POSIXBridge.openPath(port.displayPath)
        defer { POSIXBridge.closeFD(slave) }
        let payload = Data("PING".utf8)
        XCTAssertEqual(POSIXBridge.writeAll(fd: slave, payload), payload.count)
        var received = Data()
        for _ in 0..<20 {
            received.append(port.readAvailable())
            if received.count >= payload.count { break }
            Thread.sleep(forTimeInterval: 0.02)
        }
        XCTAssertEqual(received, payload)
    }

    func testInputParserKeys() {
        var parser = InputParser()
        parser.push(Data([0x09, 0x0D, 0x1B, 0x5B, 0x41, 0x1B, 0x4F, 0x51, 0x03]))
        XCTAssertEqual(parser.next(), .tab)
        XCTAssertEqual(parser.next(), .enter)
        XCTAssertEqual(parser.next(), .up)
        XCTAssertEqual(parser.next(), .function(2))
        XCTAssertEqual(parser.next(), .ctrl(3))
        XCTAssertNil(parser.next())
    }

    func testCtrlF2Sequence() {
        var parser = InputParser()
        parser.push(Data([0x1B, 0x5B, 0x31, 0x32, 0x3B, 0x35, 0x7E]))
        XCTAssertEqual(parser.next(), .ctrlFunction(2))
        parser.push(Data([0x1B, 0x5B, 0x31, 0x3B, 0x35, 0x51]))
        XCTAssertEqual(parser.next(), .ctrlFunction(2))
    }
}
