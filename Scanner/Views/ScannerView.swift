
import SwiftUI
import AVFoundation

struct ScannerView: View {
    @StateObject private var vm = ScannerViewModel()
    @State private var goSettings = false

    var body: some View {
        ZStack {
            ScannerContainerView(
                onCodeFound: { code, type in vm.handleFound(code: code, type: type) },
                onError: { error in vm.alert("Ошибка: \(error.localizedDescription)") },
                onPermissionDenied: { vm.permissionDenied() },
                torchOn: $vm.torchOn
            )
            .edgesIgnoringSafeArea(.all)

            VStack {
                Spacer()
                VStack(spacing: 14) {
                    Text("Наведите рамку на код")
                        .foregroundColor(.white)
                        .shadow(radius: 4)

                    Button {
                        vm.torchOn.toggle()
                    } label: {
                        Image(systemName: vm.torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                            .foregroundStyle(vm.torchOn ? .blue : .white)
                            .font(.title)
                            .padding(16)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .accessibilityLabel("Фонарик")
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 24)
            }
        }
        .alert(isPresented: $vm.showAlert) {
            Alert(
                title: Text("Внимание"),
                message: Text(vm.alertMessage),
                primaryButton: .default(Text("ОК")),
                secondaryButton: .default(Text("Настройки"), action: openSettings)
            )
        }
        .background(HiddenNavigationLink(navigateToDetails: $vm.navigateToDetails))
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            if vm.torchOn {
                vm.torchOn = false
            }
        }
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

private struct HiddenNavigationLink: View {
    @Binding var navigateToDetails: ScannedCode?

    private var isActiveBinding: Binding<Bool> {
        Binding<Bool>(
            get: { navigateToDetails != nil },
            set: { active in
                if !active {
                    navigateToDetails = nil
                }
            }
        )
    }

    var body: some View {
        NavigationLink(
            destination: Group {
                if let code = navigateToDetails {
                    CodeDetailView(code: code)
                } else {
                    EmptyView()
                }
            },
            isActive: isActiveBinding,
            label: { EmptyView() }
        )
        .hidden()
    }
}

