import SwiftUI
import HearthCore

/// Ряд круглых значков над шапкой: подарки, торговец, животные, копилка. Под каждым значком
/// одинаково его название, а таймер, уровень открытия или счетчик стоят плашкой на самом круге.
/// Еще не открытое видно серым, с замком.
struct TopIcons: View {
    @EnvironmentObject private var store: GameStore
    let openDaily: () -> Void
    let openShop: () -> Void
    let openVillage: () -> Void
    @State private var showPets = false
    @State private var showJournal = false
    @State private var showBarter = false

    var body: some View {
        let g = store.game
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 2) {
                TopIcon(icon: "ui_bag", label: L10n.t("top.shop"), dot: g.shopGiftReady, action: openShop)
                AdventureIcon()
                barter
                if g.dailyRewardReady {
                    TopIcon(icon: "ui_gift", label: L10n.t("top.daily"), dot: true, action: openDaily)
                }
                if store.journalTotal > 0 {
                    TopIcon(icon: "ui_book", label: L10n.t("top.journal"), dot: true) { showJournal = true }
                }
                merchant
                pets
                TopIcon(icon: "ui_piggy", label: L10n.t("top.piggy"),
                        badge: g.piggyFull ? L10n.t("top.full") : "💎\(store.state.piggyGems)",
                        dot: g.piggyFull, action: openShop)
                if !g.boostUnlocked {
                    TopIcon(icon: "ui_energy", label: L10n.t("top.boost"),
                            badge: String(format: L10n.t("top.level"), store.balance.boostLevel), locked: true) {
                        store.show(String(format: L10n.t("top.boost_locked"), store.balance.boostLevel))
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 2)
        }
        .frame(height: 60)
        .sheet(isPresented: $showPets) { PetsSheet().analyticsScreen("Pets") }
        .background(EmptyView().sheet(isPresented: $showJournal) { JournalSheet(tab: store.journalStartTab).analyticsScreen("Journal") })
        .background(EmptyView().sheet(isPresented: $showBarter) { BarterSheet().analyticsScreen("Barter") })
    }

    /// «Обмен» на выходных: точка, когда есть что отдать жителю.
    @ViewBuilder
    private var barter: some View {
        let g = store.game
        if let b = g.barter {
            TopIcon(icon: "ui_trade", label: L10n.t("barter.title"), badge: "\(b.step)/\(Barter.steps)", dot: g.barterReady) {
                showBarter = true
            }
        }
    }

    @ViewBuilder
    private var merchant: some View {
        let g = store.game
        if !g.merchantUnlocked {
            TopIcon(icon: "ui_wagon", label: L10n.t("top.merchant"),
                    badge: String(format: L10n.t("top.level"), Balance.merchantLevel), locked: true) {
                store.show(String(format: L10n.t("top.merchant_locked"), Balance.merchantLevel))
            }
        } else if let visit = store.state.merchant {
            TopIcon(icon: "ui_wagon", label: L10n.t("top.merchant"),
                    badge: clock(visit.leavesAt.timeIntervalSince(g.now())), dot: store.canDeliverMerchant) {
                store.show(L10n.t("merchant.about"))
            }
        } else if let t = g.merchantArrivesIn {
            TopIcon(icon: "ui_wagon", label: L10n.t("top.merchant"), badge: clock(t), dimmed: true) {
                store.show(String(format: L10n.t("top.merchant_soon"), clock(t)))
            }
        }
    }

    @ViewBuilder
    private var pets: some View {
        let g = store.game
        let open = Pets.all.contains { g.petAvailable($0.id) }
        if open {
            TopIcon(icon: PetArt.frame("chicken", 0), label: L10n.t("pets.title"), iconSize: 48,
                    dot: g.petGiftsReady > 0 || g.anyPetAdoptable) { showPets = true }
        } else {
            TopIcon(icon: PetArt.frame("chicken", 0), label: L10n.t("pets.title"), iconSize: 48, locked: true) {
                store.show(String(format: L10n.t("pets.locked"), L10n.t("district.farmstead")))
            }
        }
    }

    private func clock(_ t: TimeInterval) -> String {
        let s = max(0, Int(t))
        return String(format: "%d:%02d", s / 3600, s / 60 % 60)
    }
}

/// Один значок ряда: круг шириной в общую колонку, название под ним в одну строку
/// и необязательная плашка (таймер, «ур. 6», кристаллы копилки) на нижнем крае круга.
struct TopIcon: View {
    static let width: CGFloat = 60

    let icon: String
    let label: String
    var badge: String?
    /// Кадры животных - маленькая фигурка в большом пустом кадре, их рисуем крупнее.
    var iconSize: CGFloat = 24
    var dot = false
    var locked = false
    var dimmed = false
    let action: () -> Void
    @State private var bounce = false

    var body: some View {
        Button {
            Haptics.light()
            action()
        } label: {
            VStack(spacing: 2) {
                ZStack {
                    Circle().fill(Theme.card)
                    Circle().stroke(Theme.wood.opacity(0.45), lineWidth: 2)
                    PixelIcon(key: icon, size: iconSize)
                        .frame(width: 34, height: 34)
                        .clipShape(Circle())
                        .saturation(locked ? 0 : 1)
                        .opacity(locked || dimmed ? 0.5 : 1)
                        .offset(y: badge == nil ? 0 : -3)
                }
                .frame(width: 38, height: 38)
                .overlay(alignment: .topTrailing) {
                    if locked {
                        PixelIcon(key: "ui_lock", size: 14).offset(x: 3, y: -2)
                    } else if dot {
                        Circle().fill(Color(red: 0.86, green: 0.25, blue: 0.3))
                            .frame(width: 11, height: 11)
                            .overlay(Circle().stroke(.white, lineWidth: 1.5))
                            .offset(x: 2, y: -2)
                    }
                }
                .overlay(alignment: .bottom) {
                    if let badge {
                        PixelText(badge, size: 9)
                            .lineLimit(1)
                            .fixedSize()
                            .foregroundColor(Theme.text)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Color(red: 1, green: 0.96, blue: 0.86)))
                            .overlay(Capsule().stroke(Theme.wood.opacity(0.45), lineWidth: 1))
                            .offset(y: 5)
                    }
                }
                .scaleEffect(dot && bounce ? 1.08 : 1)
                .padding(.bottom, badge == nil ? 0 : 3)
                PixelText(label, size: 10)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundColor(Theme.text.opacity(locked ? 0.6 : 1))
                    .frame(width: Self.width)
            }
            .frame(width: Self.width)
        }
        .onAppear {
            guard dot else { return }
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { bounce = true }
        }
    }
}
