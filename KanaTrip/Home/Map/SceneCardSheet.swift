import SwiftUI

/// SC 장면 카드: 여행지 하나의 코스 세 개와 읽게 될 단어를 보고, 고른 코스를 시작하는 시트 (home-map.md 3.3, scene-flow.md 6).
/// 장면 띠와 코스 칸이 모두 이 시트를 연다. 행을 누르면 고르기만 하고, 시작은 아래 주 버튼 하나뿐이다.
/// 코스는 시트가 다 닫힌 뒤 덮개로 띄운다(`onStart`로 돌려준다).
struct SceneCardSheet: View {
    let scene: TripScene
    let initialCourseID: String
    let onStart: (TripCourse) -> Void

    @Environment(ProgressStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    @State private var selectedID: String?
    @State private var selectTick = 0
    @State private var contentHeight: CGFloat = 460

    private var library: ContentLibrary { .shared }

    var body: some View {
        let courses = library.courses(in: scene)
        let selected = courses.first { $0.id == (selectedID ?? initialCourseID) } ?? courses.first
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                courseCard(courses, selected: selected)
                    .padding(.top, 12)
                wordsSection
                    .padding(.top, 16)
                    .padding(.horizontal, 20)
            }
            .padding(.top, 20)
            .padding(.bottom, 8)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            startArea(selected)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 8)
                .background(SkinColor.background)
        }
        .skinBackground(.sheet)
        .sensoryFeedback(.selection, trigger: selectTick)
        // 높이 = 내용 + 주 버튼 영역 80. 글자가 크면 .large (3.3).
        .presentationDetents(typeSize >= .xLarge ? [.large] : [.height(contentHeight + 80), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(SkinColor.background)
    }

    // MARK: 제목과 순서 줄

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if !store.isSceneUnlocked(scene) {
                    Image(systemName: "lock.fill").foregroundStyle(Color.inkSecondary)
                }
                Text(scene.name)
                    .font(.title3.bold())
                    .foregroundStyle(Color.ink)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L.sceneCardTitleLabel(scene.name))
            .accessibilityAddTraits(.isHeader)
            if scene.steps.count >= 2 {
                Text(L.sceneCardOrder(a: scene.steps[0].name, b: scene.steps[1].name))
                    .font(.footnote)
                    .foregroundStyle(Color.inkSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 20)
    }

    // MARK: 코스 행

    private func courseCard(_ courses: [TripCourse], selected: TripCourse?) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(courses.enumerated()), id: \.element.id) { offset, course in
                if offset > 0 {
                    Rectangle().fill(Color.inkSecondary.opacity(0.2)).frame(height: 1).padding(.horizontal, 12)
                }
                courseRow(course, isSelected: course.id == selected?.id)
            }
        }
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal, 16)
    }

    private enum RowState { case turn, resume, done, locked }

    private func rowState(_ course: TripCourse) -> RowState {
        if store.isCompleted(course) { return .done }
        if !store.isUnlocked(course) { return .locked }
        return store.isInProgress(course) ? .resume : .turn
    }

    private func courseRow(_ course: TripCourse, isSelected: Bool) -> some View {
        let state = rowState(course)
        let kana = course.step?.kana ?? scene.kana
        let ruleMarks = course.step.map { library.ruleCards(in: $0).map(\.mark).joined() } ?? ""
        let review = state == .turn || state == .resume ? store.reviewCount(for: course) : 0
        let locked = state == .locked
        return Button {
            guard selectedID != course.id else { return }
            withAnimation(.easeInOut(duration: 0.15)) { selectedID = course.id }
            selectTick += 1
        } label: {
            HStack(spacing: 12) {
                Group {
                    switch state {
                    case .turn, .resume:
                        Image(systemName: "\(course.number).circle.fill").foregroundStyle(SkinColor.accentText)
                    case .done:
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.correct)
                    case .locked:
                        Image(systemName: "lock.fill").foregroundStyle(Color.inkSecondary)
                    }
                }
                .font(.system(size: 22))
                .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L.courseName(course))
                        .font(.headline)
                        .foregroundStyle(locked ? Color.inkSecondary : Color.ink)
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        KanaText(text: kana.joined(separator: " "), size: 20)
                            .foregroundStyle(locked ? Color.inkSecondary : Color.ink)
                        if !ruleMarks.isEmpty {
                            Text(" · ").font(.footnote).foregroundStyle(Color.inkSecondary)
                            Text(L.ruleBadge("")).font(.footnote).foregroundStyle(Color.inkSecondary)
                            KanaText(text: ruleMarks, size: 15).foregroundStyle(Color.inkSecondary)
                        }
                        if review > 0 {
                            Text(" · \(L.reviewBadge(review))").font(.footnote).foregroundStyle(Color.inkSecondary)
                        }
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 4)
                if state == .resume || state == .done {
                    Text(state == .resume ? L.courseResumeShort : L.courseDoneShort)
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSecondary)
                }
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 60)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 12).fill(Color.highlight.opacity(0.45)).padding(4)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(L.courseRowLabel(number: course.number, course: L.courseName(course), kana: kana,
                                                  status: statusLabel(course, state: state))))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private func statusLabel(_ course: TripCourse, state: RowState) -> String {
        switch state {
        case .turn: L.courseStatusTurn
        case .resume: L.courseStatusResume
        case .done: L.courseStatusDone
        case .locked: "\(L.locked), \(L.courseLocked(previous: previousName(course)))"
        }
    }

    // MARK: 단어 묶음

    private var wordsSection: some View {
        let readable = store.readableKana(in: scene)
        let words = scene.words
        return VStack(alignment: .leading, spacing: 8) {
            Text(L.sceneCardWords(scene.name))
                .font(.footnote)
                .foregroundStyle(Color.inkSecondary)
                .frame(minHeight: 18)
            CenteredFlow(spacing: 16, lineSpacing: 6, alignment: .leading) {
                ForEach(words) { word in
                    wordView(word, readable: readable)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L.wordsLabel(scene: scene.name, words: words.map { ($0.text, $0.isReadable(with: readable)) })))
    }

    /// 단어 22pt. 배운 글자는 굵게 `Ink`, 안 배운 글자는 보통 `InkSecondary`, 다 읽히면 뒤에 체크 (3.3 6번).
    private func wordView(_ word: TripWord, readable: Set<String>) -> some View {
        var text = AttributedString()
        for unit in word.units {
            var part = AttributedString(unit.kana)
            let known = !unit.isKanji && readable.contains(unit.kana)
            part.font = .system(size: 22, weight: known ? .bold : .regular)
            part.foregroundColor = known ? Color.ink : Color.inkSecondary
            part.languageIdentifier = "ja"
            text += part
        }
        return HStack(spacing: 2) {
            Text(text).environment(\.locale, Locale(identifier: "ja"))
            if word.isReadable(with: readable) {
                Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.correct)
            }
        }
    }

    // MARK: 주 버튼

    @ViewBuilder
    private func startArea(_ course: TripCourse?) -> some View {
        if let course {
            switch rowState(course) {
            case .locked:
                HStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                    Text(L.courseLocked(previous: previousName(course)))
                }
                .font(.subheadline)
                .foregroundStyle(Color.inkSecondary)
                .frame(maxWidth: .infinity, minHeight: 56)
            case let state:
                let name = L.courseName(course)
                let title = state == .done ? L.courseRedoTitle(name) : state == .resume ? L.courseResumeTitle(name) : L.courseStartTitle(name)
                PrimaryButton(title: title) {
                    onStart(course)
                    dismiss()
                }
            }
        }
    }

    /// 잠긴 코스를 여는 앞 코스 이름: 같은 여행지면 코스 이름, 읽기 a면 "{앞 여행지} 쓰기".
    private func previousName(_ course: TripCourse) -> String {
        MapCopy.previousCourseName(of: course)
    }
}

/// 지도의 칸 문구 가운데 여러 곳(장면 카드, VoiceOver, 알림)이 같이 쓰는 것.
enum MapCopy {
    /// "{앞 코스}을 끝내면 열려요"의 앞 코스: 같은 장면이면 코스 이름, 읽기 a면 "{앞 장면} 쓰기" (home-map.md 3.3).
    static func previousCourseName(of course: TripCourse, library: ContentLibrary = .shared) -> String {
        guard let previous = library.courses.last(where: { $0.globalIndex < course.globalIndex }) else { return "" }
        if previous.sceneID == course.sceneID { return L.courseName(previous) }
        let scene = library.scene(of: previous)?.name ?? ""
        return "\(scene) \(L.courseName(previous))"
    }
}
