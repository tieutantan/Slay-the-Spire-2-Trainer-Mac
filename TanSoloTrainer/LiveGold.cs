using Environment = System.Environment;
using Godot;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Runs;

namespace TanSoloTrainer;

internal static class LiveGold
{
    private static readonly string StateFile = Path.Combine(TrainerEnvironment.SettingsDirectory, "live-state");
    private static readonly string TempStateFile = StateFile + ".tmp";
    private static readonly string RequestFile = Path.Combine(TrainerEnvironment.SettingsDirectory, "live-request");
    private static Player currentPlayer;
    private static string session = "", acknowledged = "";
    private static long nextPoll, nextHeartbeat;
    private static (string Session, int? Gold, string Acknowledged) published;

    internal static void Start()
    {
        Callable.From(() =>
        {
            if (Engine.GetMainLoop() is SceneTree tree)
                tree.ProcessFrame += Tick;
        }).CallDeferred();
    }

    private static void Tick()
    {
        long now = Environment.TickCount64;
        if (now < nextPoll) return;
        nextPoll = now + 200;
        var manager = RunManager.Instance;
        var player = manager?.IsInProgress == true && manager.IsSolo()
            ? manager.DebugOnlyGetState()?.Players.FirstOrDefault() : null;
        MaxCardUpgrade.SyncExistingCards(player);

        if (!ReferenceEquals(currentPlayer, player))
        {
            currentPlayer = player;
            session = player == null ? "" : Guid.NewGuid().ToString();
            acknowledged = "";
        }

        try
        {
            if (File.Exists(RequestFile))
            {
                var request = File.ReadAllLines(RequestFile);
                File.Delete(RequestFile);
                if (player != null && ParseRequestedGold(request, session, DateTimeOffset.UtcNow.ToUnixTimeSeconds()) is int gold)
                {
                    player.Gold = gold;
                    acknowledged = request[1];
                }
            }

            var state = (Session: session, Gold: player?.Gold, Acknowledged: acknowledged);
            if (state == published && now < nextHeartbeat) return;
            Directory.CreateDirectory(TrainerEnvironment.SettingsDirectory);
            File.WriteAllText(TempStateFile,
                $"{state.Session}\n{state.Gold}\n{state.Acknowledged}\n{OpeningEnergy.Capability}\n{MaxCardUpgrade.Capability}\n{RewardCardCount.Capability}\n{StarsPerTurn.Capability}");
            File.Move(TempStateFile, StateFile, true);
            published = state;
            nextHeartbeat = now + 1000;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            nextPoll = now + 1000;
        }
    }

    internal static int? ParseRequestedGold(string[] request, string session, long now) =>
        request.Length == 4 && request[0] == session && Guid.TryParse(request[1], out _) &&
        int.TryParse(request[2], out int gold) && gold >= 0 &&
        long.TryParse(request[3], out long expires) && now <= expires ? gold : null;
}
