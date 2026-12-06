import PhotosUI
import SwiftUI
import UIKit

/// 「反馈」一级 Tab：专注于问题反馈与功能建议（支持模块选择 + 最多 3 张截图上传），不与「我的 → 官方公告」重复
struct FeedbackView: View {
    @ObservedObject var store: AppSessionStore

    @Environment(\.colorScheme) private var scheme

    @State private var selectedModule: FeedbackModule = .remoteView
    @State private var descriptionText: String = ""
    @State private var pickedPhotoItems: [PhotosPickerItem] = []
    @State private var attachedImages: [(id: UUID, image: UIImage, jpegData: Data)] = []
    @State private var isSubmitting = false
    @State private var submitMessage: String?
    @State private var submitIsError = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    headerView
                    feedbackFormSection
                }
                .auroraPageContainer(topPadding: 16, bottomPadding: 24)
            }
            .background(AuroraBackdrop())
            .navigationBarHidden(true)
            .onChange(of: pickedPhotoItems) { newItems in
                loadPickedPhotos(newItems)
            }
        }
        .auroraAccent(AuroraColor.brand)
    }

    private var headerView: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("问题反馈")
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)
            Text("提交异常问题或改进建议，帮助持续打磨体验")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var feedbackFormSection: some View {
        VStack(alignment: .leading, spacing: 16) {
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
                    HStack {
                        Text("关联车辆")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(store.displayVehicleName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
                    }

                    AuroraRowDivider()

                    Text("所属模块")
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
                                            .frame(width: 76, height: 76)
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
