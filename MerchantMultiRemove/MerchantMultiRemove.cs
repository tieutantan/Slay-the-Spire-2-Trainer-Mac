using HarmonyLib;
using MegaCrit.Sts2.Core.CardSelection;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Gold;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Entities.Merchant;
using MegaCrit.Sts2.Core.Nodes.Screens.Shops;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Multiplayer.Game;
using MegaCrit.Sts2.Core.Runs;

namespace MerchantMultiRemove;

[ModInitializer(nameof(Initialize))]
[HarmonyPatch(typeof(OneOffSynchronizer), "DoMerchantCardRemoval")]
public static class MerchantRemoval
{
    public static void Initialize()
    {
        LiveGold.Start();
        new Harmony("local.sts2.trainer.merchant-removal").PatchAll(typeof(MerchantRemoval).Assembly);
    }

    private static readonly string EnabledFile = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.UserProfile),
        "Library", "Application Support", "Slay the Spire 2 Trainer", "merchant-multi-remove.enabled");

    internal static bool EnabledInSolo =>
        RunManager.Instance.NetService.Type == NetGameType.Singleplayer && File.Exists(EnabledFile);

    private static bool Prefix(Player player, int goldCost, bool cancelable, ref Task<bool> __result)
    {
        if (!EnabledInSolo)
            return true;

        __result = SelectAndRemove(player, goldCost, cancelable);
        return false;
    }

    private static async Task<bool> SelectAndRemove(Player player, int goldCost, bool cancelable)
    {
        int count = player.Deck.Cards.Count;
        if (count == 0)
            return false;

        var prefs = new CardSelectorPrefs(CardSelectorPrefs.RemoveSelectionPrompt, 1, count)
        {
            Cancelable = cancelable,
            RequireManualConfirmation = true
        };
        var cards = (await CardSelectCmd.FromDeckForRemoval(player, prefs, null)).ToArray();
        if (cards.Length == 0)
            return false;

        await PlayerCmd.LoseGold(goldCost, player, GoldLossType.Spent);
        await CardPileCmd.RemoveFromDeck(cards, true);
        player.ExtraFields.CardShopRemovalsUsed++;
        return true;
    }
}

[HarmonyPatch(typeof(NMerchantCardRemoval), nameof(NMerchantCardRemoval.OnCardRemovalUsed))]
internal static class RepeatMerchantRemoval
{
    // The original notification marks the slot sold and disables its hitbox.
    // Purchase completion already refreshes the slot after this notification.
    private static bool Prefix(MerchantCardRemovalEntry ____removalEntry)
    {
        if (!MerchantRemoval.EnabledInSolo)
            return true;

        RecalculatePrice(____removalEntry);
        return false;
    }

    private static readonly Action<MerchantCardRemovalEntry> RecalculatePrice =
        AccessTools.MethodDelegate<Action<MerchantCardRemovalEntry>>(
            AccessTools.DeclaredMethod(typeof(MerchantCardRemovalEntry), "CalcCost"));
}
