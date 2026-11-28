import Foundation

/// Клетка карты деревни: x слева направо, y сверху вниз, по 16 пикселей пака.
public struct GridCell: Hashable, Comparable {
    public let x: Int
    public let y: Int
    public init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
    public static func < (a: GridCell, b: GridCell) -> Bool { (a.y, a.x) < (b.y, b.x) }
}

/// Площадка под предметом в клетках: нижняя часть картинки (крыши могут заходить друг за друга).
public struct Footprint: Equatable {
    public let width: Int
    public let height: Int
    public init(width: Int, height: Int) { self.width = max(1, width); self.height = max(1, height) }

    /// По размеру картинки в пикселях пака: 60% ширины и 35% высоты, не меньше клетки.
    public init(pixelWidth: Double, pixelHeight: Double) {
        self.init(width: Int((pixelWidth * 0.6 / 16).rounded()), height: Int((pixelHeight * 0.35 / 16).rounded()))
    }

    public static let one = Footprint(width: 1, height: 1)

    /// Место встает ровно по клеткам: середина нижнего края площадки на границе или середине клетки.
    public func snap(_ spot: (x: Double, y: Double)) -> (x: Double, y: Double) {
        let left = (spot.x - Double(width) / 2).rounded()
        return (left + Double(width) / 2, spot.y.rounded())
    }

    /// Клетки площадки для места spot (середина нижнего края, как в village.json).
    public func cells(at spot: (x: Double, y: Double)) -> [GridCell] {
        let s = snap(spot)
        let left = Int(s.x - Double(width) / 2), bottom = Int(s.y)
        var out: [GridCell] = []
        for y in (bottom - height)..<bottom {
            for x in left..<(left + width) { out.append(GridCell(x, y)) }
        }
        return out
    }
}

/// Что лежит на клетке карты сама по себе: трава, дорожка или река. Повторяет раскладку
/// tools/village_map.py (compose_background): если меняется карта, меняется и здесь.
public enum Terrain: Equatable {
    case grass, road, water
}

/// Что переставляет игрок на карте деревни.
public enum Placeable: Equatable {
    /// Готовая постройка.
    case building(String)
    /// Украшение, уже стоящее на карте (по id).
    case decor(Int)
    /// Новое украшение из запаса (по ключу), его еще нет на карте.
    case newDecor(String)
}

public enum VillageGrid {
    public static let width = 32
    public static let height = 134
    /// Ряды из tools/village_map.py.
    static let top = 40
    static let north = 44 + top

    static let water: Set<GridCell> = {
        var s = Set<GridCell>()
        for y in north..<(north + 5) { for x in 0..<width { s.insert(GridCell(x, y)) } }
        return s
    }()

    /// Дорожки без площади у фонтана: на площади постройкам и украшениям как раз место.
    static let roads: Set<GridCell> = {
        var s = Set<GridCell>()
        for y in Array(4..<north) + Array((north + 6)..<(north + 41)) {
            s.insert(GridCell(15, y)); s.insert(GridCell(16, y))
        }
        for y0 in [12, 26, top + 13, top + 28, north + 20, north + 39] {
            for x in 2..<30 { s.insert(GridCell(x, y0)); s.insert(GridCell(x, y0 + 1)) }
        }
        return s
    }()

    public static func terrain(_ cell: GridCell) -> Terrain {
        if water.contains(cell) { return .water }
        if roads.contains(cell) { return .road }
        return .grass
    }

    public static func inside(_ cell: GridCell) -> Bool {
        cell.x >= 0 && cell.x < width && cell.y >= 0 && cell.y < height
    }
}

extension Game {
    // MARK: - Сетка расстановки

    /// Площадка постройки по размеру ее картинки из village.json.
    public func footprint(of task: VillageTask) -> Footprint {
        guard let size = task.size, size.count == 2 else { return Footprint(width: 2, height: 1) }
        return Footprint(pixelWidth: Double(size[0]), pixelHeight: Double(size[1]))
    }

    /// По какой земле может стоять постройка: мост на дороге у реки, лодка на воде. Это то,
    /// что лежит под ней на ее родном месте; остальным только трава.
    public func allowedTerrain(of task: VillageTask) -> Set<Terrain> {
        var allowed: Set<Terrain> = [.grass]
        for cell in footprint(of: task).cells(at: (task.x, Double(task.y))) { allowed.insert(VillageGrid.terrain(cell)) }
        return allowed
    }

    /// Первая свободная от тумана строка: выше нее клетки закрыты.
    public var firstOpenRow: Int {
        guard let fog = fogRow else { return 0 }
        return Int(fog.rounded(.up)) + 1
    }

    /// Занятые клетки карты, кроме самого переставляемого предмета: площадки построек открытых
    /// районов (и стройплощадок тоже, их место занято) и украшения.
    public func occupiedCells(except item: Placeable?, decorSize: (String) -> Footprint = { _ in .one }) -> Set<GridCell> {
        var cells = Set<GridCell>()
        for task in village.allTasks {
            if item == .building(task.id) { continue }
            guard let d = village.district(of: task.id), isDistrictOpen(d) else { continue }
            cells.formUnion(footprint(of: task).cells(at: spot(of: task)))
        }
        for decor in state.placedDecor {
            if item == .decor(decor.id) { continue }
            cells.formUnion(decorSize(decor.key).cells(at: (decor.x, decor.y)))
        }
        return cells
    }

    /// Клетки, на которые нельзя поставить предмет: туман, вода и дорожки (если предмету туда нельзя),
    /// чужие площадки. Интерфейс красит их красным на сетке.
    public func blockedCells(for item: Placeable, decorSize: (String) -> Footprint = { _ in .one }) -> Set<GridCell> {
        var blocked = occupiedCells(except: item, decorSize: decorSize)
        let allowed = allowedTerrain(item)
        let open = firstOpenRow
        for y in 0..<VillageGrid.height {
            for x in 0..<VillageGrid.width {
                let cell = GridCell(x, y)
                if y < open || !allowed.contains(VillageGrid.terrain(cell)) { blocked.insert(cell) }
            }
        }
        return blocked
    }

    private func allowedTerrain(_ item: Placeable) -> Set<Terrain> {
        if case .building(let id) = item, let task = village.task(id) { return allowedTerrain(of: task) }
        return [.grass]
    }

    /// Можно ли поставить предмет так, чтобы середина нижнего края площадки была в spot.
    /// Постройке нужен еще запас под крышу до тумана (buildingFogMargin).
    public func canPlace(_ item: Placeable, size: Footprint, at spot: (x: Double, y: Double),
                         decorSize: (String) -> Footprint = { _ in .one }) -> Bool {
        fits(item, size: size, at: spot, blocked: blockedCells(for: item, decorSize: decorSize))
    }

    /// То же, что canPlace, по готовому набору красных клеток: интерфейс считает его один раз
    /// в начале перестановки и проверяет место на каждом шаге пальца.
    public func fits(_ item: Placeable, size: Footprint, at spot: (x: Double, y: Double), blocked: Set<GridCell>) -> Bool {
        let s = size.snap(spot)
        if case .building = item, s.y < (fogRow ?? 0) + Self.buildingFogMargin { return false }
        return size.cells(at: s).allSatisfy { VillageGrid.inside($0) && !blocked.contains($0) }
    }

    /// Ставит предмет на место после подтверждения игроком. false - место занято, ничего не меняется.
    @discardableResult
    public func place(_ item: Placeable, size: Footprint, at spot: (x: Double, y: Double),
                      decorSize: (String) -> Footprint = { _ in .one }) -> Bool {
        guard canPlace(item, size: size, at: spot, decorSize: decorSize) else { return false }
        let s = size.snap(spot)
        switch item {
        case .building(let id):
            return moveBuilding(id, x: s.x, y: s.y)
        case .decor(let id):
            guard state.placedDecor.contains(where: { $0.id == id }) else { return false }
            moveDecor(id: id, x: s.x, y: s.y)
            return true
        case .newDecor(let key):
            return placeDecor(key, x: s.x, y: s.y) != nil
        }
    }

    /// Ближайшее к spot свободное место для предмета (по спирали из клеток), чтобы новое украшение
    /// сразу стояло на зеленом. nil - места нет на 12 клеток вокруг.
    public func freeSpot(for item: Placeable, size: Footprint, near spot: (x: Double, y: Double),
                         decorSize: (String) -> Footprint = { _ in .one }) -> (x: Double, y: Double)? {
        let start = size.snap(spot)
        let blocked = blockedCells(for: item, decorSize: decorSize)
        for r in 0...12 {
            for dy in -r...r {
                for dx in -r...r where max(abs(dx), abs(dy)) == r {
                    let s = (x: start.x + Double(dx), y: start.y + Double(dy))
                    if fits(item, size: size, at: s, blocked: blocked) { return s }
                }
            }
        }
        return nil
    }
}
