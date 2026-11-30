using System.Globalization;
using MegaCrit.Sts2.Core.Multiplayer.Game;
using MegaCrit.Sts2.Core.Runs;

namespace TanSoloTrainer;

internal static class TrainerEnvironment
{
    internal static readonly string SettingsDirectory = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.UserProfile),
        "Library", "Application Support", "Slay the Spire 2 Trainer");

    internal static bool IsSolo(this RunManager manager) => manager?.NetService?.Type == NetGameType.Singleplayer;

    internal static int? ReadIntSetting(string settingFile, int min, int max)
    {
        try
        {
            ReadOnlySpan<char> value = File.ReadAllText(settingFile).AsSpan().Trim();
            return int.TryParse(value, NumberStyles.None, CultureInfo.InvariantCulture, out int parsed) &&
                parsed >= min && parsed <= max ? parsed : null;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }
}
