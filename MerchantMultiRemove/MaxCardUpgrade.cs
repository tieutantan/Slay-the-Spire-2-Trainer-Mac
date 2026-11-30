using HarmonyLib;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Multiplayer.Game;
using MegaCrit.Sts2.Core.Runs;

namespace MerchantMultiRemove;

internal static class MaxCardUpgrade
{
    internal const string Capability = "max-card-upgrade";
    private static readonly string EnabledFile = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.UserProfile),
        "Library", "Application Support", "Slay the Spire 2 Trainer", "max-card-upgrade.enabled");
    private static Player upgradedPlayer;

    internal static void SyncExistingCards(Player player)
    {
        if (player == null || !File.Exists(EnabledFile))
        {
            upgradedPlayer = null;
            return;
        }

        if (ReferenceEquals(player, upgradedPlayer))
            return;

        var cards = player.Piles.SelectMany(pile => pile.Cards).ToArray();
        foreach (var card in cards)
            UpgradeToMax(card);

        upgradedPlayer = player;
    }

    private static void UpgradeToMax(CardModel card)
    {
        while (card.IsUpgradable)
        {
            card.UpgradeInternal();
            card.FinalizeUpgradeInternal();
        }
    }

    // The starting deck and saved deck are assembled before the run is active.
    [HarmonyPatch(typeof(RunManager), nameof(RunManager.Launch))]
    private static class UpgradeRunDeck
    {
        private static void Prefix(RunManager __instance)
        {
            if (__instance.NetService?.Type == NetGameType.Singleplayer)
                SyncExistingCards(__instance.DebugOnlyGetState()?.Players.FirstOrDefault());
        }
    }

    // Deck additions, transformations and combat cards all enter piles here.
    [HarmonyPatch(typeof(CardPile), nameof(CardPile.AddInternal))]
    private static class UpgradeIncomingCard
    {
        private static void Prefix(CardModel __0)
        {
            var manager = RunManager.Instance;
            if (__0.IsMutable && __0.IsUpgradable &&
                manager?.NetService?.Type == NetGameType.Singleplayer &&
                manager.DebugOnlyGetState() is { } run &&
                ReferenceEquals(__0.Owner?.RunState, run) &&
                File.Exists(EnabledFile))
                UpgradeToMax(__0);
        }
    }
}
