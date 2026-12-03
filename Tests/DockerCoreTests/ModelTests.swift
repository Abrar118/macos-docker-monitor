import XCTest
@testable import DockerCore

final class ModelTests: XCTestCase {
    func testFormatPortsAndComposeProject() {
        XCTAssertEqual(extractComposeProject("a=1,com.docker.compose.project=demo-api-service,b=2"), "demo-api-service")
        XCTAssertNil(extractComposeProject("a=1"))

        XCTAssertEqual(formatPorts("0.0.0.0:5442->5432/tcp, [::]:5442->5432/tcp"), "5442→5432")
        XCTAssertEqual(
            formatPorts("0.0.0.0:4566->4566/tcp, [::]:4566->4566/tcp, 0.0.0.0:4510->4510/tcp, 8080/tcp"),
            "4566, 4510 +1"
        )
        XCTAssertNil(formatPorts(""))
    }

    func testParseContainersSortsAndMergesStats() throws {
        let ps = """
        {"ID":"f899fd7ae804","Names":"project_dev_db","Image":"postgres:14","State":"exited","Status":"Exited (0) 5m ago","HealthStatus":"none","Ports":"0.0.0.0:5442->5432/tcp","Labels":"com.docker.compose.project=demo-api-service"}
        {"ID":"a5df5860c853","Names":"demo-localstack","Image":"localstack/localstack","State":"running","Status":"Up 12m (healthy)","HealthStatus":"healthy","Ports":"0.0.0.0:4566->4566/tcp","Labels":"com.docker.compose.project=demo-api-service"}
        """
        let stats = """
        {"ID":"a5df5860c853","Name":"demo-localstack","CPUPerc":"1.84%","MemUsage":"214.2MiB / 15.3GiB","MemPerc":"1.37%","NetIO":"12.4kB / 4.2kB","BlockIO":"8.1MB / 0B"}
        """

        let snap = try parseContainers(psStdout: ps, statsStdout: stats)
        XCTAssertEqual(snap.runningCount, 1)
        XCTAssertEqual(snap.totalCount, 2)
        XCTAssertEqual(snap.containers[0].name, "demo-localstack")
        XCTAssertTrue(snap.containers[0].isRunning)
        XCTAssertEqual(snap.containers[0].stats?.cpuPerc, "1.84%")
        XCTAssertEqual(snap.containers[1].name, "project_dev_db")
        XCTAssertFalse(snap.containers[1].isRunning)
        XCTAssertEqual(snap.containers[1].ports, "5442→5432")
    }

    func testParseImagesVolumesAndDiskSummary() throws {
        let imgs = try parseImages("""
        {"ID":"6c3cdc2ebab2","Repository":"localstack/localstack","Tag":"latest","Size":"1.13GB","CreatedSince":"7 days ago","Containers":"1"}
        {"ID":"abcdef123456","Repository":"<none>","Tag":"<none>","Size":"50MB","CreatedSince":"1 day ago","Containers":"0"}
        """)
        XCTAssertEqual(imgs.count, 2)
        XCTAssertEqual(imgs[0].displayName, "localstack/localstack:latest")
        XCTAssertFalse(imgs[0].isUnused)
        XCTAssertTrue(imgs[1].isDangling)
        XCTAssertTrue(imgs[1].isUnused)

        let vols = try parseVolumes(dfVolumesJson: """
        [
          {"Name":"demo_pg_data","Driver":"local","Size":"82.3MB","Links":"1","Labels":"com.docker.compose.project=demo-api-service"},
          {"Name":"orphan_vol","Driver":"local","Size":"0B","Links":"0","Labels":""}
        ]
        """)
        XCTAssertEqual(vols.count, 2)
        XCTAssertEqual(vols[0].size, "82.3MB")
        XCTAssertFalse(vols[0].isUnused)
        XCTAssertTrue(vols[1].isUnused)

        let df = try parseDiskSummary("""
        {"Type":"Images","Size":"1.58GB","TotalCount":"3","Active":"3","Reclaimable":"0B (0%)"}
        {"Type":"Containers","Size":"590.3kB","TotalCount":"4","Active":"0","Reclaimable":"590.3kB (100%)"}
        {"Type":"Local Volumes","Size":"134.7MB","TotalCount":"2","Active":"2","Reclaimable":"0B (0%)"}
        {"Type":"Build Cache","Size":"0B","TotalCount":"0","Active":"0","Reclaimable":"0B"}
        """)
        XCTAssertEqual(df.images?.size, "1.58GB")
        XCTAssertEqual(df.containers?.size, "590.3kB")
        XCTAssertEqual(df.volumes?.size, "134.7MB")
        XCTAssertEqual(df.buildCache?.size, "0B")
    }

    func testNotchLayoutCalculatorCoexistenceAndFrames() {
        XCTAssertEqual(
            NotchLayoutCalculator.resolveEffectivePlacement(preference: .auto, peerRunning: false, defaultPairedSide: .right),
            .full
        )
        XCTAssertEqual(
            NotchLayoutCalculator.resolveEffectivePlacement(preference: .auto, peerRunning: true, defaultPairedSide: .right),
            .right
        )
        XCTAssertEqual(
            NotchLayoutCalculator.resolveEffectivePlacement(preference: .left, peerRunning: true, defaultPairedSide: .right),
            .left
        )

        let geometry = NotchGeometry(
            screenFrame: CGRect(x: 0, y: 0, width: 1800, height: 1169),
            notchRect: CGRect(x: 790, y: 1131, width: 220, height: 38)
        )

        let leftFrame = NotchLayoutCalculator.collapsedFrame(
            geometry: geometry,
            placement: .left,
            leftWidth: 60,
            rightWidth: 0
        )
        XCTAssertEqual(leftFrame, CGRect(x: 784, y: 1101, width: 116, height: 38))

        let rightFrame = NotchLayoutCalculator.collapsedFrame(
            geometry: geometry,
            placement: .right,
            leftWidth: 0,
            rightWidth: 74
        )
        XCTAssertEqual(rightFrame, CGRect(x: 900, y: 1101, width: 116, height: 38))
        XCTAssertEqual(leftFrame.maxX, rightFrame.minX) // Exact half-notch split at x = 900
        XCTAssertEqual(rightFrame.maxX - 6, geometry.notchRect.maxX) // Zero right spill

        let fullFrame = NotchLayoutCalculator.collapsedFrame(
            geometry: geometry,
            placement: .full,
            leftWidth: 0,
            rightWidth: 0
        )
        XCTAssertEqual(fullFrame, CGRect(x: 784, y: 1101, width: 232, height: 38))

        let wrapFrame = NotchLayoutCalculator.collapsedFrame(
            geometry: geometry,
            placement: .wrap,
            leftWidth: 46,
            rightWidth: 52
        )
        XCTAssertEqual(wrapFrame, CGRect(x: 730, y: 1125, width: 346, height: 44))

        let expanded = NotchLayoutCalculator.expandedFrame(
            geometry: geometry,
            contentWidth: 464,
            contentHeight: 380
        )
        XCTAssertEqual(expanded, CGRect(x: 652, y: 735, width: 496, height: 434))
        XCTAssertEqual(expanded.maxY, 1169)
    }
}
