using Environment = System.Environment;
using Godot;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Multiplayer.Game;
using MegaCrit.Sts2.Core.Runs;

namespace MerchantMultiRemove;

internal static class LiveGold
{
    private static readonly string Folder = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.UserProfile),
        "Library", "Application Support", "Slay the Spire 2 Trainer");
    private static readonly string StateFile = Path.Combine(Folder, "live-state");
    private static readonly string RequestFile = Path.Combine(Folder, "live-request");
    private static Player currentPlayer;
    private static string session = "", acknowledged = "";
    private static long nextPoll, nextHeartbeat;
    private static string published;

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
        var player = manager?.IsInProgress == true && manager.NetService?.Type == NetGameType.Singleplayer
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
                if (player != null && request.Length == 4 && request[0] == session &&
                    Guid.TryParse(request[1], out _) && int.TryParse(request[2], out int gold) && gold >= 0 &&
                    long.TryParse(request[3], out long expires) && DateTimeOffset.UtcNow.ToUnixTimeSeconds() <= expires)
                {
                    player.Gold = gold;
                    acknowledged = request[1];
                }
            }

            string state = $"{session}\n{player?.Gold}\n{acknowledged}\n{OpeningEnergy.Capability}\n{MaxCardUpgrade.Capability}";
            if (state == published && now < nextHeartbeat) return;
            Directory.CreateDirectory(Folder);
            File.WriteAllText(StateFile + ".tmp", state);
            File.Move(StateFile + ".tmp", StateFile, true);
            published = state;
            nextHeartbeat = now + 1000;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            nextPoll = now + 1000;
        }
    }
}
