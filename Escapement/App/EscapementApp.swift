import SwiftUI
import AppKit

@main
struct EscapementApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var viewModel = BenchViewModel()

    var body: some Scene {
        WindowGroup("Escapement") {
            ContentView(viewModel: viewModel)
                .onAppear {
                    appDelegate.viewModel = viewModel
                }
        }
        .defaultSize(width: 1440, height: 900)
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unifiedCompact(showsTitle: false))
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Import Screen Recording…") {
                    viewModel.showImportDialog = true
                }
                .keyboardShortcut("i", modifiers: [.command])

                Button("Save Current Curve to Library") {
                    viewModel.saveCurrentToLibrary()
                }
                .keyboardShortcut("s", modifiers: [.command])

                Divider()

                Button("Export Library JSON…") {
                    viewModel.exportLibraryPack()
                }

                Button("Import Library JSON…") {
                    viewModel.importLibraryPack()
                }
            }

            CommandGroup(after: .pasteboard) {
                Button("Copy Active Code Export") {
                    viewModel.copyCode()
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])

                Button("Cycle Export Format") {
                    viewModel.cycleExportFormat()
                }
                .keyboardShortcut("e", modifiers: [.command])
            }

            CommandMenu("Motion") {
                Button("Interrupt / Toggle Target") {
                    viewModel.interruptOrReplay()
                }
                .keyboardShortcut(.space, modifiers: [])

                Divider()

                Button("Step Backward 1 Frame") {
                    viewModel.simulation.stepFrame(deltaFrames: -1, paramsA: viewModel.paramsA, paramsB: viewModel.paramsB)
                }
                .keyboardShortcut(.leftArrow, modifiers: [])

                Button("Step Forward 1 Frame") {
                    viewModel.simulation.stepFrame(deltaFrames: 1, paramsA: viewModel.paramsA, paramsB: viewModel.paramsB)
                }
                .keyboardShortcut(.rightArrow, modifiers: [])

                Button("Jump Backward 10 Frames") {
                    viewModel.simulation.stepFrame(deltaFrames: -10, paramsA: viewModel.paramsA, paramsB: viewModel.paramsB)
                }
                .keyboardShortcut(.leftArrow, modifiers: [.shift])

                Button("Jump Forward 10 Frames") {
                    viewModel.simulation.stepFrame(deltaFrames: 10, paramsA: viewModel.paramsA, paramsB: viewModel.paramsB)
                }
                .keyboardShortcut(.rightArrow, modifiers: [.shift])

                Divider()

                Button("Cycle Playback Speed") {
                    viewModel.simulation.cyclePlaybackSpeed()
                }
                .keyboardShortcut("s", modifiers: [])

                Button("Toggle A/B Race Ghost") {
                    viewModel.compareEnabled.toggle()
                }
                .keyboardShortcut("b", modifiers: [])

                Button("Toggle Escapement Audio Ticks") {
                    viewModel.audioEnabled.toggle()
                }
                .keyboardShortcut("m", modifiers: [])

                Button("Toggle Force Touch Haptics") {
                    viewModel.hapticsEnabled.toggle()
                }
                .keyboardShortcut("h", modifiers: [])

                Button("Cycle Specimen Idiom") {
                    viewModel.cycleIdiom()
                }
                .keyboardShortcut("i", modifiers: [])

                Divider()

                Button("Reset Spring Parameters") {
                    viewModel.resetParameters()
                }
                .keyboardShortcut("r", modifiers: [.command, .option])
            }

            CommandGroup(after: .sidebar) {
                Button("Bench") { viewModel.mode = .bench }
                    .keyboardShortcut("1", modifiers: [.command])
                Button("Reverse-Engineer") { viewModel.mode = .reverseEngineer }
                    .keyboardShortcut("2", modifiers: [.command])
                Button("Library") { viewModel.mode = .library }
                    .keyboardShortcut("3", modifiers: [.command])

                Divider()

                Button("Toggle Preset Sidebar") { viewModel.showLeftRail.toggle() }
                    .keyboardShortcut("s", modifiers: [.command, .control])
                Button("Toggle Inspector") { viewModel.showRightInspector.toggle() }
                    .keyboardShortcut("i", modifiers: [.command, .option])

                Divider()

                Menu("Appearance") {
                    ForEach(AppearanceOverride.allCases) { opt in
                        Button(opt.rawValue) {
                            viewModel.appearanceOverride = opt
                        }
                    }
                }
            }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var viewModel: BenchViewModel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        if let idx = args.firstIndex(of: "--qa-suite"), idx + 1 < args.count {
            let outputDir = args[idx + 1]
            Task { @MainActor in
                await QARunner.runSuite(outputDir: outputDir)
            }
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first else { return }
        viewModel?.analyzeVideo(url: url)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
