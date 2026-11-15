namespace SimCenter.Agent.Infrastructure.Hosting;

/// <summary>
/// Agent 실행 인자 중 Agent 자신이 쓰는 스위치를 떼어 낸 결과.
/// 남은 인자(<see cref="HostArgs"/>)만 호스트의 명령줄 설정으로 넘긴다 —
/// 값 없는 스위치 뒤에 다른 인자가 오면 명령줄 설정 공급자가 그 인자를 스위치의 값으로 먹어 버린다.
/// </summary>
public sealed class AgentLaunchOptions
{
    /// <summary>창 없이 트레이로만 시작하는 스위치(Windows 시작프로그램 바로가기가 붙인다).</summary>
    public const string MinimizedSwitch = "--minimized";

    private AgentLaunchOptions(bool startMinimized, IReadOnlyList<string> hostArgs)
    {
        StartMinimized = startMinimized;
        HostArgs = hostArgs;
    }

    /// <summary><see cref="MinimizedSwitch"/>가 있었는지.</summary>
    public bool StartMinimized { get; }

    /// <summary>Agent 스위치를 뺀 나머지 인자(원래 순서 유지).</summary>
    public IReadOnlyList<string> HostArgs { get; }

    /// <summary>
    /// 실행 인자에서 <see cref="MinimizedSwitch"/>(대소문자 무시, 정확히 일치)를 떼어 낸다.
    /// <c>--minimized=true</c>·<c>-minimized</c> 같은 변형은 스위치로 보지 않고 호스트 인자로 남긴다.
    /// </summary>
    /// <exception cref="ArgumentNullException"><paramref name="args"/>가 null.</exception>
    public static AgentLaunchOptions Parse(IReadOnlyList<string> args)
    {
        ArgumentNullException.ThrowIfNull(args);

        var hostArgs = args.Where(arg => !IsMinimizedSwitch(arg)).ToArray();
        return new AgentLaunchOptions(hostArgs.Length != args.Count, hostArgs);
    }

    /// <summary>
    /// 창을 띄우지 않고 트레이로만 시작할지. 계정 연결 전(<paramref name="isPaired"/> = false)이면
    /// 연결 코드를 넣어야 하므로 스위치가 있어도 창을 띄운다.
    /// </summary>
    public bool ShouldStartHidden(bool isPaired) => StartMinimized && isPaired;

    private static bool IsMinimizedSwitch(string arg) =>
        string.Equals(arg, MinimizedSwitch, StringComparison.OrdinalIgnoreCase);
}
