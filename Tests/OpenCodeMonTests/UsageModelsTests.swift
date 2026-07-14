import Testing
import OpenCodeMonCore

@Suite("UsageModels Tests")
struct UsageModelsTests {

    @Test("PeriodUsage.zero has all zero values")
    func periodUsageZero() {
        let zero = PeriodUsage.zero
        #expect(zero.sessions == 0)
        #expect(zero.totalTokens == 0)
        #expect(zero.cost == 0)
    }

    @Test("PeriodUsage totalTokens sums input and output")
    func totalTokensCalculation() {
        let usage = PeriodUsage(sessions: 5, tokensInput: 1000, tokensOutput: 500, tokensCacheRead: 2000, tokensCacheWrite: 100, cost: 0.05)
        #expect(usage.totalTokens == 1500)
    }

    @Test("ModelUsage displayName extracts last segment")
    func modelDisplayName() {
        let model = ModelUsage(model: "opencode-go/deepseek-v4-pro", sessions: 3, tokens: 5000, cost: 0.1)
        #expect(model.displayName == "deepseek-v4-pro")
    }

    @Test("ModelUsage displayName handles plain name")
    func modelDisplayNamePlain() {
        let model = ModelUsage(model: "gpt-4", sessions: 1, tokens: 1000, cost: 0.02)
        #expect(model.displayName == "gpt-4")
    }

    @Test("UsageFormatting tokenCount formats correctly")
    func tokenCountFormatting() {
        #expect(UsageFormatting.tokenCount(500) == "500")
        #expect(UsageFormatting.tokenCount(1500) == "1.5K")
        #expect(UsageFormatting.tokenCount(2_500_000) == "2.5M")
    }

    @Test("UsageFormatting costString formats correctly")
    func costStringFormatting() {
        #expect(UsageFormatting.costString(0.001) == "$0.001")
        #expect(UsageFormatting.costString(1.24) == "$1.24")
        #expect(UsageFormatting.costString(15.50) == "$15.50")
    }
}
