import SwiftUI
import UIKit
import HearthCore

/// Режим расстановки на карте деревни: поверх карты проступает сетка, свободные клетки чуть
/// зеленые, занятые (дорожки, река, туман, чужие постройки и украшения) красные. Предмет ездит
/// за пальцем, площадка под ним подсвечивается, а ставится он только кнопкой «Поставить».
struct PlacingItem: Equatable {
    let item: Placeable
    /// Спрайт предмета.
    let sprite: String
    let size: Footprint
    /// Красные клетки для этого предмета: считаются один раз в начале перестановки.
    let blocked: Set<GridCell>
    /// Место по клеткам после последнего отпускания пальца.
    var x: Double
    var y: Double
    /// Сдвиг пальцем прямо сейчас, в клетках карты.
    var drag: CGSize = .zero

    /// Новое украшение из запаса: на кнопке «Поставить сюда».
    var isNew: Bool { if case .newDecor = item { return true } else { return false } }

    /// Где сейчас предмет с учетом пальца, в клетках.
    var live: (x: Double, y: Double) { (x + Double(drag.width), y + Double(drag.height)) }

    /// Место по сетке, куда встанет предмет, если отпустить палец сейчас.
    var snapped: (x: Double, y: Double) { size.snap(live) }

    /// Можно ли поставить сюда (то же правило, что в ядре: Game.fits).
    func fits(_ game: Game) -> Bool { game.fits(item, size: size, at: snapped, blocked: blocked) }

    /// Сдвиг предмета на экране от места stored (где он стоит в сохранении), в точках.
    func offset(from stored: (x: Double, y: Double), cell: CGFloat) -> CGSize {
        CGSize(width: CGFloat(live.x - stored.x) * cell, height: CGFloat(live.y - stored.y) * cell)
    }

    /// Начать перестановку: площадка и красные клетки для этого предмета, место по сетке.
    @MainActor
    static func begin(_ item: Placeable, game: Game, at spot: (x: Double, y: Double)) -> PlacingItem? {
        let sprite: String
        let size: Footprint
        switch item {
        case .building(let id):
            guard let task = game.village.task(id) else { return nil }
            sprite = task.building
            size = game.footprint(of: task)
        case .decor(let id):
            guard let decor = game.state.placedDecor.first(where: { $0.id == id }) else { return nil }
            sprite = decor.key
            size = PlaceArt.footprint(decor.key)
        case .newDecor(let key):
            sprite = key
            size = PlaceArt.footprint(key)
        }
        let s = size.snap(spot)
        return PlacingItem(item: item, sprite: sprite, size: size,
                           blocked: game.blockedCells(for: item, decorSize: PlaceArt.decorSizes(game)), x: s.x, y: s.y)
    }

    static func == (a: PlacingItem, b: PlacingItem) -> Bool {
        a.item == b.item && a.x == b.x && a.y == b.y && a.drag == b.drag
    }
}

/// Размеры площадок по картинкам.
@MainActor
enum PlaceArt {
    /// Площадка украшения по его картинке; без пака - одна клетка.
    static func footprint(_ key: String) -> Footprint {
        if let cached = cache[key] { return cached }
        let fp = Sprites.image(key).map { Footprint(pixelWidth: Double($0.size.width), pixelHeight: Double($0.size.height)) } ?? .one
        cache[key] = fp
        return fp
    }

    private static var cache: [String: Footprint] = [:]

    /// Площадки всех украшений на карте заранее: ядру нужна обычная функция, без главного потока.
    static func decorSizes(_ game: Game) -> (String) -> Footprint {
        var sizes: [String: Footprint] = [:]
        for decor in game.state.placedDecor { sizes[decor.key] = footprint(decor.key) }
        return { sizes[$0] ?? .one }
    }
}

/// Сетка на всю карту одной картинкой в пикселях карты (16 на клетку), растянутой без
/// сглаживания, как и сам фон: линии и заливка такие же четкие пиксели, как трава и дома.
@MainActor
enum GridArt {
    static func image(blocked: Set<GridCell>, firstRow: Int) -> UIImage {
        let cell = 16
        let size = CGSize(width: VillageGrid.width * cell, height: VillageGrid.height * cell)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let c = ctx.cgContext
            let free = UIColor(red: 0.55, green: 0.95, blue: 0.45, alpha: 0.16).cgColor
            let taken = UIColor(red: 0.93, green: 0.22, blue: 0.2, alpha: 0.34).cgColor
            let line = UIColor(white: 1, alpha: 0.32).cgColor
            let corner = UIColor(white: 1, alpha: 0.7).cgColor
            for y in max(0, firstRow - 1)..<VillageGrid.height {
                for x in 0..<VillageGrid.width {
                    let r = CGRect(x: x * cell, y: y * cell, width: cell, height: cell)
                    c.setFillColor(blocked.contains(GridCell(x, y)) ? taken : free)
                    c.fill(r)
                    // линия по верху и левому краю клетки и светлая точка в углу
                    c.setFillColor(line)
                    c.fill(CGRect(x: r.minX, y: r.minY, width: CGFloat(cell), height: 1))
                    c.fill(CGRect(x: r.minX, y: r.minY + 1, width: 1, height: CGFloat(cell - 1)))
                    c.setFillColor(corner)
                    c.fill(CGRect(x: r.minX, y: r.minY, width: 1, height: 1))
                }
            }
        }
    }
}

/// Сетка поверх карты в режиме расстановки.
struct PlacementGrid: View {
    let image: UIImage
    let scale: CGFloat

    var body: some View {
        Image(uiImage: image)
            .resizable()
            .interpolation(.none)
            .frame(width: image.size.width * scale, height: image.size.height * scale)
            .allowsHitTesting(false)
            .transition(.opacity)
    }
}

/// Площадка под предметом: клетки, куда он встанет. Зеленая - можно, красная - нельзя.
struct PlacementFootprint: View {
    let placing: PlacingItem
    let ok: Bool
    let scale: CGFloat

    var body: some View {
        let cell = 16 * scale
        let s = placing.snapped
        let w = CGFloat(placing.size.width), h = CGFloat(placing.size.height)
        let left = CGFloat(s.x) - w / 2, top = CGFloat(s.y) - h
        let color = ok ? Color(red: 0.35, green: 0.85, blue: 0.3) : Color(red: 0.92, green: 0.2, blue: 0.18)
        ZStack(alignment: .topLeading) {
            Rectangle().fill(color.opacity(0.45))
            // пиксельная рамка: толщина в один пиксель карты
            Rectangle().strokeBorder(color, lineWidth: scale * 1.5)
        }
        .frame(width: w * cell, height: h * cell)
        .offset(x: left * cell, y: top * cell)
        .allowsHitTesting(false)
        .animation(.easeOut(duration: 0.08), value: s.x)
        .animation(.easeOut(duration: 0.08), value: s.y)
    }
}

/// Новое украшение из запаса, пока оно не поставлено: ездит за пальцем.
struct NewDecorGhost: View {
    @Binding var placing: PlacingItem?
    let scale: CGFloat

    var body: some View {
        if let p = placing, case .newDecor(let key) = p.item {
            let image = Sprites.image(key)
            let w = (image?.size.width ?? 16) * scale, h = (image?.size.height ?? 16) * scale
            let cell = 16 * scale
            DecorIcon(key: key, size: max(w, h))
                .frame(width: w, height: h)
                .scaleEffect(1.12, anchor: .bottom)
                .shadow(color: .black.opacity(0.35), radius: 4, y: 3)
                .offset(x: CGFloat(p.live.x) * cell - w / 2, y: CGFloat(p.live.y) * cell - h)
                .highPriorityGesture(PlacementDrag.gesture($placing, scale: scale))
                .transition(.scale(scale: 0.5, anchor: .bottom).combined(with: .opacity))
        }
    }
}

/// Перетаскивание предмета в режиме расстановки: пока палец на экране, предмет едет плавно,
/// после отпускания встает на ближайшие клетки.
@MainActor
enum PlacementDrag {
    static func gesture(_ placing: Binding<PlacingItem?>, scale: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { v in move(placing, by: v.translation, scale: scale) }
            .onEnded { _ in settle(placing, scale: scale) }
    }

    /// Сдвиг пальца в точках экрана переводится в клетки карты.
    static func move(_ placing: Binding<PlacingItem?>, by translation: CGSize, scale: CGFloat) {
        let cell = 16 * scale
        placing.wrappedValue?.drag = CGSize(width: translation.width / cell, height: translation.height / cell)
    }

    /// Предмет встает по сетке.
    static func settle(_ placing: Binding<PlacingItem?>, scale: CGFloat) {
        guard var p = placing.wrappedValue, p.drag != .zero else { return }
        let s = p.snapped
        p.x = s.x
        p.y = s.y
        p.drag = .zero
        withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { placing.wrappedValue = p }
        Haptics.light()
    }
}

/// Нижняя панель режима расстановки вместо «К полю»: подсказка, «Отмена» и «Поставить».
struct PlacementBar: View {
    let ok: Bool
    let isNew: Bool
    let cancel: () -> Void
    let confirm: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Label {
                Text(L10n.t(ok ? "place.hint" : "place.blocked"))
            } icon: {
                Image(systemName: ok ? "hand.draw.fill" : "exclamationmark.triangle.fill")
            }
            .font(Pixel.font(14))
            .foregroundColor(ok ? Theme.text : Color(red: 0.7, green: 0.15, blue: 0.12))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(PixelSlice(key: "ui_paper", inset: 4, scale: 2))
            .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
            .animation(.easeOut(duration: 0.15), value: ok)

            HStack(spacing: 10) {
                Button(action: cancel) {
                    Label(L10n.t("place.cancel"), systemImage: "xmark")
                        .font(Pixel.font(17))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(PixelSlice(key: "ui_btn_wood", inset: 5, scale: 2))
                }
                Button(action: confirm) {
                    Label(L10n.t(isNew ? "place.confirm_new" : "place.confirm"), systemImage: "checkmark")
                        .font(Pixel.font(17))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(PixelSlice(key: "ui_btn_green", inset: 5, scale: 2).saturation(ok ? 1 : 0))
                        .opacity(ok ? 1 : 0.6)
                }
                .disabled(!ok)
            }
            .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
        }
    }
}
