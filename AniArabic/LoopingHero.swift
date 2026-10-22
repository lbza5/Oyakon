import SwiftUI

/// Duplicated end pages let swiping and automatic paging cross the seam naturally.
struct LoopingHero<Card: View>: View {
    let items: [Anime]
    let enabled: Bool
    let language: AppLanguage
    @ViewBuilder let card: (Anime) -> Card
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var page = 1
    @GestureState private var dragging = false
    @State private var visible = true
    @State private var paused = false

    private var pages: [Anime] {
        guard items.count > 1, let first = items.first, let last = items.last else { return items }
        return [last] + items + [first]
    }
    private var active: Int {
        guard items.count > 1 else { return 0 }
        return CarouselPosition.logicalIndex(page: page, count: items.count)
    }
    private var autoplay: Bool { enabled && visible && items.count > 1 && !paused && !dragging && !reduceMotion && !voiceOver }

    var body: some View {
        VStack(spacing: 14) {
            TabView(selection: $page) {
                ForEach(Array(pages.enumerated()), id: \.offset) { index, anime in
                    card(anime).padding(.horizontal, 2).tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 440)
            .simultaneousGesture(DragGesture(minimumDistance: 10)
                .updating($dragging) { _, state, _ in state = true })
            .onScrollVisibilityChange(threshold: 0.3) { visible = $0 }
            HStack(spacing: 8) {
                Spacer()
                ForEach(items.indices, id: \.self) { index in
                    Button {
                        withAnimation(reduceMotion ? nil : .smooth(duration: 0.45)) {
                            page = items.count > 1 ? index + 1 : 0
                        }
                    } label: {
                        Capsule().fill(index == active ? Color.accentColor : Color.secondary.opacity(0.25))
                            .frame(width: index == active ? 23 : 6, height: 5)
                            .frame(minWidth: 20, minHeight: 32)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(items[index].displayTitle(for: language))
                    .accessibilityAddTraits(index == active ? .isSelected : [])
                }
                Spacer()
                if items.count > 1 && !reduceMotion && !voiceOver {
                    Button { paused.toggle() } label: {
                        Image(systemName: paused ? "play.fill" : "pause.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary).frame(width: 32, height: 32)
                    }
                    .accessibilityLabel(language == .arabic
                        ? (paused ? "استئناف العرض التلقائي" : "إيقاف العرض التلقائي")
                        : (paused ? "Resume carousel" : "Pause carousel"))
                }
            }
            .padding(.horizontal, 4)
        }
        .onAppear { page = items.count > 1 ? 1 : 0 }
        .onChange(of: items.map(\.id)) { _, _ in page = items.count > 1 ? 1 : 0 }
        .task(id: autoplay) {
            guard autoplay else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                guard autoplay && !Task.isCancelled else { return }
                withAnimation(.smooth(duration: 0.55)) { page += 1 }
            }
        }
        .task(id: page) {
            guard items.count > 1, page == 0 || page == items.count + 1 else { return }
            do { try await Task.sleep(for: .milliseconds(600)) } catch { return }
            guard !Task.isCancelled else { return }
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                page = CarouselPosition.wrappedPage(page: page, count: items.count)
            }
        }
    }
}
