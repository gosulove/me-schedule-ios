import SwiftUI

/// S1 shell: title only. Home content arrives in S3.
struct HomeView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("My Plan")
                .font(Tokens.Font.screenTitle)
                .foregroundStyle(Tokens.Color.textPrimary)
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Tokens.Spacing.pageMargin)
        .padding(.top, 8)
        .background(Tokens.Color.background.ignoresSafeArea())
    }
}

#Preview { HomeView() }
