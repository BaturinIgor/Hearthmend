import XCTest
@testable import HearthCore

/// Сетка расстановки на карте деревни: клетки, дорожки, занятые места, подтверждение.
final class VillageGridTests: XCTestCase {
    /// Вся деревня отстроена: тумана нет, все постройки можно двигать.
    private func builtVillage() -> Game {
        let g = Game(state: nil, seed: 3)
        g.state.stars = 1_000_000
        for _ in 0..<10 {
            for task in g.village.allTasks where !g.state.completedTasks.contains(task.id) { _ = g.complete(taskId: task.id) }
        }
        XCTAssertEqual(g.state.completedTasks.count, g.village.allTasks.count)
        XCTAssertNil(g.fogRow)
        return g
    }

    func testFootprintSnapsToCells() {
        let fp = Footprint(width: 2, height: 1)
        XCTAssertEqual(fp.snap((10.3, 50.6)).x, 10)
        XCTAssertEqual(fp.snap((10.3, 50.6)).y, 51)
        XCTAssertEqual(fp.cells(at: (10.3, 50.6)), [GridCell(9, 50), GridCell(10, 50)])
        let one = Footprint.one
        XCTAssertEqual(one.snap((7.2, 3)).x, 7.5)
        XCTAssertEqual(one.cells(at: (7.2, 3)), [GridCell(7, 2)])
        XCTAssertEqual(Footprint(pixelWidth: 64, pixelHeight: 96), Footprint(width: 2, height: 2))
        XCTAssertEqual(Footprint(pixelWidth: 8, pixelHeight: 10), .one, "не меньше клетки")
    }

    func testTerrainMatchesMapScript() {
        XCTAssertEqual(VillageGrid.terrain(GridCell(15, 20)), .road, "главная дорога")
        XCTAssertEqual(VillageGrid.terrain(GridCell(5, 104)), .road, "поперечная у площади")
        XCTAssertEqual(VillageGrid.terrain(GridCell(3, 86)), .water, "река")
        XCTAssertEqual(VillageGrid.terrain(GridCell(10, 108)), .grass, "площадь у фонтана открыта для построек")
        XCTAssertEqual(VillageGrid.terrain(GridCell(4, 118)), .grass)
    }

    func testEveryBuildingHasSizeAndFitsItsHome() {
        let g = builtVillage()
        for task in g.village.allTasks {
            XCTAssertEqual(task.size?.count, 2, "размер картинки в village.json: \(task.id)")
            let fp = g.footprint(of: task)
            XCTAssertTrue(g.canPlace(.building(task.id), size: fp, at: (task.x, Double(task.y))),
                          "родное место свободно: \(task.id)")
        }
    }

    func testHomesDoNotOverlap() {
        let g = builtVillage()
        var seen: [GridCell: String] = [:]
        for task in g.village.allTasks {
            for cell in g.footprint(of: task).cells(at: (task.x, Double(task.y))) {
                XCTAssertNil(seen[cell], "\(task.id) наезжает на \(seen[cell] ?? "")")
                seen[cell] = task.id
            }
        }
    }

    func testRoadsWaterAndNeighboursAreRed() {
        let g = builtVillage()
        let home = g.village.task("square_home")!
        let fp = g.footprint(of: home)
        // на поперечную дорожку у площади (ряды 104-105)
        XCTAssertFalse(g.canPlace(.building(home.id), size: fp, at: (5, 105)))
        // в реку
        XCTAssertFalse(g.canPlace(.building(home.id), size: fp, at: (5, 87)))
        // на соседа: место пасечника
        let bee = g.village.task("square_beekeeper")!
        XCTAssertFalse(g.canPlace(.building(home.id), size: fp, at: g.spot(of: bee)))
        // за край карты
        XCTAssertFalse(g.canPlace(.building(home.id), size: fp, at: (0.2, 118)))
        // а рядом на траве можно
        XCTAssertNotNil(g.freeSpot(for: .building(home.id), size: fp, near: (5, 105)))
        let blocked = g.blockedCells(for: .building(home.id))
        XCTAssertTrue(blocked.contains(GridCell(5, 104)))
        XCTAssertFalse(fp.cells(at: g.spot(of: home)).contains { blocked.contains($0) }, "свое место не красное")
    }

    func testBridgeAndBoatKeepTheirGround() {
        let g = builtVillage()
        XCTAssertTrue(g.allowedTerrain(of: g.village.task("river_boat")!).contains(.water))
        XCTAssertTrue(g.allowedTerrain(of: g.village.task("river_bridge")!).contains(.road))
        XCTAssertEqual(g.allowedTerrain(of: g.village.task("square_home")!), [.grass])
    }

    func testFogIsRed() {
        let g = Game(state: nil, seed: 3)
        let fog = try! XCTUnwrap(g.fogRow)
        let decor = Placeable.newDecor("decor_bush")
        g.state.decorOwned = ["decor_bush": 1]
        XCTAssertFalse(g.canPlace(decor, size: .one, at: (5, fog - 2)))
        XCTAssertTrue(g.blockedCells(for: decor).contains(GridCell(5, Int(fog) - 1)))
        XCTAssertFalse(g.place(decor, size: .one, at: (5, fog - 2)))
        XCTAssertEqual(g.state.decorOwned["decor_bush"], 1, "на красное не ставится и не тратится")
    }

    func testConfirmMovesBuildingOntoGrid() {
        let g = builtVillage()
        let home = g.village.task("square_home")!
        let fp = g.footprint(of: home)
        let target = try! XCTUnwrap(g.freeSpot(for: .building(home.id), size: fp, near: (6.3, 130.4)))
        XCTAssertTrue(g.place(.building(home.id), size: fp, at: target))
        XCTAssertEqual(g.spot(of: home).x, target.x)
        XCTAssertEqual(g.spot(of: home).y, target.y)
        XCTAssertEqual(g.spot(of: home).y, g.spot(of: home).y.rounded(), "основание ровно по клетке")
        // старое место теперь свободно для другого
        let blocked = g.blockedCells(for: .newDecor("decor_bush"))
        XCTAssertFalse(blocked.contains(fp.cells(at: (home.x, Double(home.y)))[0]))
    }

    func testRefusedMoveChangesNothing() {
        let g = builtVillage()
        let home = g.village.task("square_home")!
        XCTAssertFalse(g.place(.building(home.id), size: g.footprint(of: home), at: (15.5, 60)), "на главной дороге")
        XCTAssertNil(g.state.buildingSpots[home.id])
    }

    func testNewDecorFromStockAndMoveDecor() {
        let g = builtVillage()
        g.state.decorOwned = ["decor_bush": 2]
        let spot = try! XCTUnwrap(g.freeSpot(for: .newDecor("decor_bush"), size: .one, near: (20, 120)))
        XCTAssertTrue(g.place(.newDecor("decor_bush"), size: .one, at: spot))
        XCTAssertEqual(g.state.decorOwned["decor_bush"], 1)
        let placed = try! XCTUnwrap(g.state.placedDecor.last)
        // второй куст на то же место нельзя, рядом можно
        XCTAssertFalse(g.canPlace(.newDecor("decor_bush"), size: .one, at: spot))
        XCTAssertTrue(g.canPlace(.decor(placed.id), size: .one, at: spot), "свое место не мешает")
        let next = try! XCTUnwrap(g.freeSpot(for: .decor(placed.id), size: .one, near: (spot.x + 1, spot.y)))
        XCTAssertTrue(g.place(.decor(placed.id), size: .one, at: next))
        XCTAssertEqual(g.state.placedDecor.last?.x, next.x)
        // украшение занимает клетку и для построек
        XCTAssertTrue(g.blockedCells(for: .building("square_home")).contains(GridCell(Int(next.x), Int(next.y) - 1)))
    }

    func testFreeSpotIsAlwaysGreen() {
        let g = builtVillage()
        for task in g.village.allTasks.prefix(12) {
            let fp = g.footprint(of: task)
            for y in stride(from: 100.0, through: 130, by: 7) {
                if let s = g.freeSpot(for: .building(task.id), size: fp, near: (12, y)) {
                    XCTAssertTrue(g.canPlace(.building(task.id), size: fp, at: s), "\(task.id) \(s)")
                }
            }
        }
    }
}
