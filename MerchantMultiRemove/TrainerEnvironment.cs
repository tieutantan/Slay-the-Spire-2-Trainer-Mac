using MegaCrit.Sts2.Core.Multiplayer.Game;
using MegaCrit.Sts2.Core.Runs;

namespace MerchantMultiRemove;

internal static class TrainerEnvironment
{
    internal static readonly string SettingsDirectory = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.UserProfile),
        "Library", "Application Support", "Slay the Spire 2 Trainer");

    internal static bool IsSolo(this RunManager manager) => manager?.NetService?.Type == NetGameType.Singleplayer;
}
