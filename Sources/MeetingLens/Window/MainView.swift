import SwiftUI

/// Everything in the main window.
struct MainView: View {
    @Bindable var model: AppModel
    @FocusState private var isListFocused: Bool

    var body: some View {
        NavigationSplitView {
            SidebarView(model: model, isFocused: $isListFocused)
                .navigationSplitViewColumnWidth(min: 220, ideal: 252, max: 340)
        } detail: {
            Group {
                if let meeting = model.shownMeeting {
                    MeetingPage(model: model, meeting: meeting).id(meeting.id)
                        // Otherwise the title gets the keyboard, and the next key that is pressed replaces it.
                        .onAppear { isListFocused = true }
                } else {
                    LivePage(model: model)
                }
            }
            // Long text must not make the page higher than the window.
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            .background(Color.paper)
        }
        .frame(minWidth: 840, minHeight: 540)
        .sheet(item: $model.sheet) { sheet in
            switch sheet {
            case .consent: ConsentView(model: model)
            case .offer: OfferView(model: model)
            }
        }
        .alert("Move \u{201C}\(model.deleting?.displayTitle ?? "")\u{201D} to the Trash?", isPresented: isDeleting, presenting: model.deleting) { meeting in
            Button("Move to Trash", role: .destructive) { model.delete(meeting) }
            Button("Cancel", role: .cancel) {}
        } message: { meeting in
            Text(meeting.copy == nil ? "You can put the file back from there." : "You can put the file back from there. The copy in your folder stays.")
        }
        .alert("Something went wrong", isPresented: hasProblem) {
            Button("OK") {}
        } message: {
            Text(model.problem ?? "")
        }
        .tint(.you)
    }

    private var isDeleting: Binding<Bool> {
        Binding { model.deleting != nil } set: { if !$0 { model.deleting = nil } }
    }

    private var hasProblem: Binding<Bool> {
        Binding { model.problem != nil } set: { if !$0 { model.problem = nil } }
    }
}
