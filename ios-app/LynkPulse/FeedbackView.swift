import PhotosUI
import SwiftUI
import UIKit

/// 「反馈」一级 Tab：官方问题反馈（支持模块选择 + 最多 3 张截图上传）与官方公告动态
struct FeedbackView: View {
    @ObservedObject var store: AppSessionStore

    @Environment(\.colorScheme) private var scheme

    @State private var selectedTab: Int = 0
    @State private var selectedModule: FeedbackModule = .remoteView
    @State private var descriptionText: String = ""
    @State private var pickedPhotoItems: [PhotosPickerItem] = []
    @State private var attachedImages: [(id: UUID, image: UIImage, jpegData: Data)] = []
    @State private var isSubmitting = false
    @State private var submitMessage: String?
    @State private var submitIsError = false

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy/MM/dd HH:mm"
        return df
    }()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    headerView
                    segmentSwitcher

                    if selectedTab == 0 {
                        feedbackFormSection
                    } else {
                        announcementsSection
                    }
                }
                .padding(.horizontal, AuroraMetrics.pagePadding)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(AuroraBackdrop())
            .navigationBarHidden(true)
            .task {
                if store.announcements.isEmpty {
                    store.refreshAnnouncements()
                }
            }
            .onChange(of: pickedPhotoItems) { newItems in
                loadPickedPhotos(newItems)
            }
            .refreshable {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                store.refreshAnnouncements()
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }
        .auroraAccent(AuroraColor.brand)
    }

    private var headerView: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("反馈与公告")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(.primary)
            Text("向服务团队提交使用建议，查看最新官方通知")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var segmentSwitcher: some View {
        HStack(spacing: 6) {
            segmentPill(title: "提交反馈", icon: "paperplane", tag: 0)
            segmentPill(title: "官方公告", icon: "megaphone", tag: 1)
        }
        .padding(4)
        .background(AuroraSurface.warmTint(scheme), in: Capsule())
    }

    private func segmentPill(title: String, icon: String, tag: Int) -> some View {
        let active = selectedTab == tag
        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.easeInOut(duration: 0.18)) {
                selectedTab = tag
            }
            if tag == 1 && store.announcements.isEmpty {
                store.refreshAnnouncements()
            }
        } label: {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(active ? Color.white : Color.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(
                    Group {
                        if active {
                            Capsule().fill(AuroraColor.brand)
                        } else {
                            Color.clear
                        }
                    }
                )
        }
        .buttonStyle(AuroraPressStyle(scale: 0.97))
    }

    // MARK: - Feedback Form

    private var feedbackFormSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            if store.boundVehicle == nil {
                AuroraEmptyState(
                    icon: "car.fill",
                    title: "请先绑定车辆",
                    message: "问题反馈需关联已绑定车辆以定位车机版本与会话状态，请先在「首页」扫码绑定车辆。",
                    compact: false
                )
                .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    Text("反馈模块")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(FeedbackModule.allCases) { module in
                            let selected = selectedModule == module
                            Button {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                selectedModule = module
                            } label: {
                                Text(module.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(selected ? AuroraColor.brand : Color.primary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .padding(.horizontal, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(selected ? AuroraSurface.heroHighlight(scheme) : AuroraSurface.warmTint(scheme))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(selected ? AuroraColor.goldStroke : Color.clear, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(AuroraPressStyle(scale: 0.97))
                        }
                    }

                    AuroraRowDivider()

                    Text("问题描述或改进建议")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)

                    ZStack(alignment: .topLeading) {
                        TextEditor(text: $descriptionText)
                            .frame(minHeight: 118)
                            .scrollContentBackground(.hidden)
                            .padding(8)
                            .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                        if descriptionText.isEmpty {
                            Text("请描述具体现象、车机端状态或复现步骤…")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 16)
                                .allowsHitTesting(false)
                        }
                    }

                    HStack {
                        Text("附加截图（最多 3 张）")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        Spacer()
                        PhotosPicker(
                            selection: $pickedPhotoItems,
                            maxSelectionCount: 3,
                            matching: .images
                        ) {
                            Label("选择图片", systemImage: "photo.badge.plus")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AuroraColor.brand)
                        }
                    }

                    if !attachedImages.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(attachedImages, id: \.id) { item in
                                    ZStack(alignment: .topTrailing) {
                                        Image(uiImage: item.image)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 78, height: 78)
                                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                                        Button {
                                            attachedImages.removeAll { $0.id == item.id }
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .font(.callout)
                                                .foregroundStyle(.white, AuroraColor.danger)
                                        }
                                        .offset(x: 4, y: -4)
                                    }
                                    .padding(.top, 4)
                                    .padding(.trailing, 4)
                                }
                            }
                        }
                    }

                    if let submitMessage {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: submitIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                .foregroundStyle(submitIsError ? AuroraColor.danger : AuroraColor.success)
                            Text(submitMessage)
                                .font(.caption)
                                .foregroundStyle(submitIsError ? AuroraColor.danger : AuroraColor.success)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(11)
                        .background(
                            submitIsError ? AuroraColor.dangerTint : AuroraColor.successTint,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                    }

                    Button {
                        submitFeedback()
                    } label: {
                        HStack(spacing: 8) {
                            if isSubmitting {
                                ProgressView()
                                    .tint(.white)
                                    .controlSize(.small)
                            }
                            Text(isSubmitting ? "正在提交…" : "提交反馈")
                        }
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .primary))
                    .disabled(isSubmitting || descriptionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(18)
                .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
            }
        }
    }

    // MARK: - Announcements Feed

    private var announcementsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if store.isLoadingAnnouncements && store.announcements.isEmpty {
                HStack {
                    Spacer()
                    ProgressView("正在同步官方公告…")
                        .padding(.vertical, 36)
                    Spacer()
                }
                .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
            } else if let err = store.announcementsError, store.announcements.isEmpty {
                AuroraEmptyState(
                    icon: "wifi.exclamationmark",
                    title: "暂未能加载公告",
                    message: err,
                    actionTitle: "重试",
                    action: { store.refreshAnnouncements() }
                )
                .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
            } else if store.announcements.isEmpty {
                AuroraEmptyState(
                    icon: "megaphone",
                    title: "暂无官方公告",
                    message: "下拉刷新即可同步最新通知。",
                    actionTitle: "刷新公告",
                    action: { store.refreshAnnouncements() }
                )
                .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
            } else {
                ForEach(store.announcements) { item in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            if item.isOfficial {
                                Text("官方")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(AuroraColor.brand)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(AuroraColor.brandTint, in: Capsule())
                            }
                            if let author = item.authorName {
                                Text(author)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.primary)
                            }
                            Spacer()
                            if let date = item.createdDate {
                                Text(Self.dateFormatter.string(from: date))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Text(item.text)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }
                    .padding(16)
                    .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
                }
            }
        }
    }

    // MARK: - Actions

    private func loadPickedPhotos(_ items: [PhotosPickerItem]) {
        Task {
            var loaded: [(id: UUID, image: UIImage, jpegData: Data)] = []
            for item in items.prefix(3) {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let uiImage = UIImage(data: data),
                   let jpeg = uiImage.jpegData(compressionQuality: 0.78) {
                    loaded.append((UUID(), uiImage, jpeg))
                }
            }
            await MainActor.run {
                attachedImages = loaded
            }
        }
    }

    private func submitFeedback() {
        guard let vehicle = store.boundVehicle else { return }
        let text = descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        isSubmitting = true
        submitMessage = nil
        submitIsError = false
        let module = selectedModule
        let images = attachedImages.map(\.jpegData)

        Task {
            defer { Task { @MainActor in isSubmitting = false } }
            do {
                let receiptId = try await MobileAPIClient.shared.submitFeedback(
                    bindingId: vehicle.bindingId,
                    module: module,
                    description: text,
                    jpegImages: images
                )
                await MainActor.run {
                    submitIsError = false
                    submitMessage = "反馈已提交成功（回执编号 #\(receiptId)），感谢你的支持。"
                    descriptionText = ""
                    pickedPhotoItems = []
                    attachedImages = []
                    store.appendLog("已提交官方反馈（#\(receiptId)）。")
                }
            } catch {
                await MainActor.run {
                    submitIsError = true
                    submitMessage = "提交失败：\(error.localizedDescription)"
                    store.appendLog("提交反馈失败：\(error.localizedDescription)", isError: true)
                }
            }
        }
    }
}
