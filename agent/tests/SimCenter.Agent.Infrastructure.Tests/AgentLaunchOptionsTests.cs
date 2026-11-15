using SimCenter.Agent.Infrastructure.Hosting;

namespace SimCenter.Agent.Infrastructure.Tests;

public class AgentLaunchOptionsTests
{
    [Fact]
    public void Parse_WithoutSwitch_StartsWithWindow_AndPassesArgsThrough()
    {
        var options = AgentLaunchOptions.Parse(["--Agent:UdpPort", "20778"]);

        Assert.False(options.StartMinimized);
        Assert.Equal(["--Agent:UdpPort", "20778"], options.HostArgs);
    }

    [Fact]
    public void Parse_EmptyArgs_StartsWithWindow()
    {
        var options = AgentLaunchOptions.Parse([]);

        Assert.False(options.StartMinimized);
        Assert.Empty(options.HostArgs);
    }

    [Theory]
    [InlineData("--minimized")]
    [InlineData("--Minimized")]
    [InlineData("--MINIMIZED")]
    public void Parse_MinimizedSwitch_IsRecognized_CaseInsensitively(string flag)
    {
        var options = AgentLaunchOptions.Parse([flag]);

        Assert.True(options.StartMinimized);
    }

    [Fact]
    public void Parse_RemovesMinimizedSwitch_FromHostArgs_KeepingOtherArgsInOrder()
    {
        // 값 없는 스위치를 명령줄 설정 공급자에 넘기면 다음 인자를 값으로 먹어 버리므로 떼어 내야 한다.
        var options = AgentLaunchOptions.Parse(["--minimized", "--Agent:UdpPort", "20778"]);

        Assert.True(options.StartMinimized);
        Assert.Equal(["--Agent:UdpPort", "20778"], options.HostArgs);
    }

    [Fact]
    public void Parse_DoesNotTreatSimilarArgs_AsMinimizedSwitch()
    {
        var options = AgentLaunchOptions.Parse(["--minimized=false", "-minimized", "/minimized"]);

        Assert.False(options.StartMinimized);
        Assert.Equal(["--minimized=false", "-minimized", "/minimized"], options.HostArgs);
    }

    [Fact]
    public void Parse_NullArgs_Throws()
    {
        Assert.Throws<ArgumentNullException>(() => AgentLaunchOptions.Parse(null!));
    }

    [Theory]
    [InlineData(true, true, true)]    // 시작프로그램 실행 + 계정 연결됨 → 트레이로만
    [InlineData(true, false, false)]  // 계정 연결 전이면 연결 코드를 넣어야 하므로 창을 띄운다
    [InlineData(false, true, false)]  // 사용자가 직접 실행 → 창
    [InlineData(false, false, false)]
    public void ShouldStartHidden_OnlyWhenMinimizedAndPaired(bool minimized, bool isPaired, bool expected)
    {
        var options = AgentLaunchOptions.Parse(minimized ? ["--minimized"] : []);

        Assert.Equal(expected, options.ShouldStartHidden(isPaired));
    }
}
