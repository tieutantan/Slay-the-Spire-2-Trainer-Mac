using System.Reflection;
using System.Runtime.CompilerServices;
using System.Runtime.ExceptionServices;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Entities.CardRewardAlternatives;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Factories;
using MegaCrit.Sts2.Core.Helpers;
using MegaCrit.Sts2.Core.Hooks;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Nodes.Cards.Holders;
using MegaCrit.Sts2.Core.Nodes.CommonUi;
using MegaCrit.Sts2.Core.Nodes.Screens.CardSelection;
using MegaCrit.Sts2.Core.Random;
using MegaCrit.Sts2.Core.Rewards;
using MegaCrit.Sts2.Core.Rooms;
using MegaCrit.Sts2.Core.Runs;

namespace TanSoloTrainer;

internal static class RewardCardCount
{
    internal const string Capability = "reward-card-count-2";
    internal const int MinimumSetting = 1;
    internal const int MaximumSetting = 999;
    private const int DefaultOptionCount = 3;

    internal static string SettingFile = Path.Combine(
        TrainerEnvironment.SettingsDirectory, "reward-card-count");

    private static readonly AccessTools.FieldRef<CardReward, int> OptionCountField =
        AccessTools.FieldRefAccess<CardReward, int>("<OptionCount>k__BackingField");

    internal static bool HasResolvedOptionCount => OptionCountField != null;

    internal static int? ReadSetting(string settingFile) =>
        TrainerEnvironment.ReadIntSetting(settingFile, MinimumSetting, MaximumSetting);

    private static void ApplyToCombatRewards(AbstractRoom room, IEnumerable<Reward> rewards)
    {
        if (rewards == null ||
            !RunManager.Instance.IsSolo() ||
            room?.RoomType is not (RoomType.Monster or RoomType.Elite) ||
            ReadSetting(SettingFile) is not int count)
        {
            return;
        }

        foreach (var reward in rewards)
        {
            if (reward is CardReward cardReward && !cardReward.IsPopulated)
                OptionCountField(cardReward) = count;
        }
    }

    [HarmonyPatch(typeof(RewardsSet), "GenerateRewardsFor")]
    internal static class ApplyRoomRewardCount
    {
        private static void Postfix(AbstractRoom __1, List<Reward> __result) =>
            ApplyToCombatRewards(__1, __result);
    }

    [HarmonyPatch(typeof(Hook), nameof(Hook.ModifyRewards))]
    internal static class ApplyModifiedRewardCount
    {
        private static void Postfix(List<Reward> __2, AbstractRoom __3) =>
            ApplyToCombatRewards(__3, __2);
    }

    [HarmonyPatch(typeof(CardFactory), nameof(CardFactory.CreateForReward),
        new[] { typeof(Player), typeof(int), typeof(CardCreationOptions) })]
    internal static class GuardRewardPoolExhaustion
    {
        internal static readonly MethodInfo CreateSingleForRewardMethod = typeof(CardFactory)
            .GetMethods(BindingFlags.NonPublic | BindingFlags.Static)
            .Single(method => method.Name == nameof(CardFactory.CreateForReward) &&
                method.GetParameters() is { Length: 3 } parameters &&
                parameters[1].ParameterType != typeof(int));

        private static readonly Action<Player, CardModel, decimal, Rng> RollForUpgrade =
            AccessTools.MethodDelegate<Action<Player, CardModel, decimal, Rng>>(
                AccessTools.DeclaredMethod(typeof(CardFactory), "RollForUpgrade",
                    new[] { typeof(Player), typeof(CardModel), typeof(decimal), typeof(Rng) }));

        internal static bool HasResolvedHelpers => CreateSingleForRewardMethod != null && RollForUpgrade != null;

        private static bool Prefix(Player player, int cardCount, CardCreationOptions options,
            ref IEnumerable<CardCreationResult> __result)
        {
            if (cardCount <= DefaultOptionCount || !RunManager.Instance.IsSolo())
                return true;

            var blacklist = new HashSet<CardModel>();
            var results = new List<CardCreationResult>();
            for (int i = 0; i < cardCount; i++)
            {
                CardModel card;
                try
                {
                    card = (CardModel)CreateSingleForRewardMethod.Invoke(null, new object[] { player, blacklist, options })!;
                }
                catch (TargetInvocationException error) when (
                    error.InnerException is InvalidOperationException && results.Count > 0)
                {
                    // Stop cleanly once all distinct eligible cards in the pool are exhausted.
                    break;
                }
                catch (TargetInvocationException error) when (error.InnerException != null)
                {
                    ExceptionDispatchInfo.Capture(error.InnerException).Throw();
                    return false;
                }

                blacklist.Add(card.CanonicalInstance);
                results.Add(new CardCreationResult(card));
                if (!options.Flags.HasFlag(CardCreationFlags.NoUpgradeRoll))
                {
                    Rng rng = options.RngOverride ?? player.PlayerRng.Rewards;
                    RollForUpgrade(player, card, 0m, rng);
                }
            }

            if (!options.Flags.HasFlag(CardCreationFlags.NoModifyHooks) &&
                Hook.TryModifyCardRewardOptions(player.RunState, player, results, options, out var modifiers))
            {
                TaskHelper.RunSafely(Hook.AfterModifyingCardRewardOptions(player.RunState, modifiers));
            }

            __result = results;
            return false;
        }
    }

    [HarmonyPatch(typeof(NCardRewardSelectionScreen), nameof(NCardRewardSelectionScreen.RefreshOptions))]
    internal static class LayoutManyCardChoices
    {
        private const float ColPitch = 300f;
        private const float RowPitch = 380f;
        private const float ViewportTopOffset = -168f;
        private const float ViewportBottomOffset = 340f;
        private const float ViewportHeight = ViewportBottomOffset - ViewportTopOffset;
        private const float FirstRowTop = 128f;
        private const float BottomScrollPadding = 132f;
        private const float WheelScrollMultiplier = 2f;
        private const string ScrollContainerName = "TrainerCardScroll";
        private static readonly ConditionalWeakTable<NCardRewardSelectionScreen, ScrollState> ScrollStates = new();

        internal static bool TryGetGridLayout(int count, out int cols, out int rows, out float scale, out bool scrollable)
        {
            if (count <= 5)
            {
                cols = count;
                rows = 1;
                scale = 1f;
                scrollable = false;
                return false;
            }
            if (count == 6)
            {
                cols = 6;
                rows = 1;
                scale = 0.85f;
            }
            else if (count <= 12)
            {
                cols = (count + 1) / 2;
                rows = 2;
                scale = 0.65f;
            }
            else
            {
                cols = 6;
                rows = (count + cols - 1) / cols;
                scale = 0.60f;
            }
            scrollable = rows > 2;
            return true;
        }

        internal static (float X, float Y) GetCardSlot(int index, int count, int cols, int rows, bool scrollable)
        {
            int row = index / cols;
            int col = index % cols;
            int colsInRow = row == rows - 1 ? count - row * cols : cols;
            float x = (col - (colsInRow - 1) * 0.5f) * ColPitch;
            float y = scrollable ? row * RowPitch : (row - (rows - 1) * 0.5f) * RowPitch;
            return (x, y);
        }

        private static void Postfix(
            NCardRewardSelectionScreen __instance,
            IReadOnlyList<CardCreationResult> options,
            Control ____cardRow,
            ref Tween ____cardTween,
            Control ____ui)
        {
            var holders = ____cardRow.GetChildren().OfType<NGridCardHolder>().ToList();
            int count = holders.Count;
            if (!TryGetGridLayout(count, out int cols, out int rows, out float scale, out bool scrollable))
            {
                ____cardRow.Scale = Vector2.One;
                return;
            }

            ____cardRow.Scale = Vector2.One * scale;
            ____cardTween?.Kill();
            var tween = __instance.CreateTween().SetParallel(true);
            ____cardTween = tween;

            ScrollState scrollState = scrollable
                ? ConfigureScrollView(__instance, ____ui, ____cardRow, rows, scale)
                : null;

            for (int i = 0; i < count; i++)
            {
                int row = i / cols;
                (float x, float y) = GetCardSlot(i, count, cols, rows, scrollable);
                var holder = holders[i];

                holder.Position = Vector2.Zero;
                tween.TweenProperty(holder, "position", new Vector2(x, y), 0.5)
                    .SetEase(Tween.EaseType.Out)
                    .SetTrans(Tween.TransitionType.Expo);
                tween.TweenProperty(holder, "modulate", Colors.White, 1.0)
                    .SetEase(Tween.EaseType.Out)
                    .SetTrans(Tween.TransitionType.Cubic)
                    .From(Colors.Black);

                if (rows > 1)
                {
                    int left = i > 0 ? i - 1 : count - 1;
                    int right = i + 1 < count ? i + 1 : 0;
                    int up = row > 0 ? i - cols : i;
                    int down = row + 1 < rows ? Math.Min(count - 1, i + cols) : i;
                    holder.FocusNeighborLeft = holders[left].GetPath();
                    holder.FocusNeighborRight = holders[right].GetPath();
                    holder.FocusNeighborTop = holders[up].GetPath();
                    holder.FocusNeighborBottom = holders[down].GetPath();
                }

                if (scrollState != null)
                {
                    float rowY = y;
                    if (holder.GetNodeOrNull<Control>("%Hitbox") is { } hitbox)
                        hitbox.GuiInput += scrollState.HandleInput;
                    holder.FocusEntered += () => scrollState.EnsureRowVisible(rowY);
                }
            }
        }

        private static ScrollState ConfigureScrollView(
            NCardRewardSelectionScreen screen,
            Control ui,
            Control cardRow,
            int rows,
            float scale)
        {
            float contentHeight = FirstRowTop + (rows - 1) * RowPitch * scale + BottomScrollPadding;
            float maxScroll = Math.Max(0f, contentHeight - ViewportHeight);

            if (ScrollStates.TryGetValue(screen, out var state))
            {
                state.Reset(maxScroll);
                return state;
            }

            var scrollClip = new Control
            {
                Name = ScrollContainerName,
                ClipContents = true,
                MouseFilter = Control.MouseFilterEnum.Pass,
                AnchorLeft = 0f,
                AnchorRight = 1f,
                AnchorTop = 0.5f,
                AnchorBottom = 0.5f,
                OffsetTop = ViewportTopOffset,
                OffsetBottom = ViewportBottomOffset,
            };

            ui.AddChild(scrollClip);
            ui.MoveChild(scrollClip, cardRow.GetIndex());
            cardRow.Reparent(scrollClip, false);
            cardRow.AnchorLeft = 0.5f;
            cardRow.AnchorRight = 0.5f;
            cardRow.AnchorTop = 0f;
            cardRow.AnchorBottom = 0f;
            cardRow.OffsetLeft = 0f;
            cardRow.OffsetRight = 0f;

            var track = new ColorRect
            {
                Color = new Color(1f, 1f, 1f, 0.14f),
                MouseFilter = Control.MouseFilterEnum.Ignore,
                AnchorLeft = 0.5f,
                AnchorRight = 0.5f,
                AnchorTop = 0f,
                AnchorBottom = 1f,
                OffsetLeft = 560f,
                OffsetRight = 566f,
                OffsetTop = 16f,
                OffsetBottom = -16f,
            };
            var thumb = new ColorRect
            {
                Color = new Color(0.94f, 0.78f, 0.32f, 0.85f),
                MouseFilter = Control.MouseFilterEnum.Ignore,
                AnchorLeft = 0f,
                AnchorRight = 1f,
                AnchorTop = 0f,
                AnchorBottom = 0f,
            };
            track.AddChild(thumb);
            scrollClip.AddChild(track);

            state = new ScrollState(screen, cardRow, track, thumb, scale, maxScroll);
            ScrollStates.AddOrUpdate(screen, state);
            scrollClip.GuiInput += state.HandleInput;
            ui.GuiInput += state.HandleInput;
            return state;
        }

        private sealed class ScrollState
        {
            private readonly NCardRewardSelectionScreen screen;
            private readonly Control cardRow;
            private readonly Control track;
            private readonly ColorRect thumb;
            private readonly float scale;
            private float maxScroll;
            private float scrollY;
            private InputEvent lastHandledEvent;

            internal ScrollState(
                NCardRewardSelectionScreen screen,
                Control cardRow,
                Control track,
                ColorRect thumb,
                float scale,
                float maxScroll)
            {
                this.screen = screen;
                this.cardRow = cardRow;
                this.track = track;
                this.thumb = thumb;
                this.scale = scale;
                this.maxScroll = maxScroll;
                ApplyScroll();
            }

            internal void Reset(float nextMaxScroll)
            {
                maxScroll = nextMaxScroll;
                scrollY = 0f;
                ApplyScroll();
            }

            internal void HandleInput(InputEvent ev)
            {
                if (!screen.IsVisibleInTree() || maxScroll <= 0f || ReferenceEquals(ev, lastHandledEvent))
                    return;
                if (ev is InputEventMouseButton mb && !mb.Pressed)
                    return;

                float drag = ScrollHelper.GetDragForScrollEvent(ev);
                if (Math.Abs(drag) < 0.001f)
                    return;

                lastHandledEvent = ev;
                float step = ev is InputEventPanGesture ? drag : drag * WheelScrollMultiplier;
                scrollY = Math.Clamp(scrollY - step, 0f, maxScroll);
                ApplyScroll();
            }

            internal void EnsureRowVisible(float rowY)
            {
                if (maxScroll <= 0f || NControllerManager.Instance?.IsUsingDirectionalNavigation != true)
                    return;

                float centerInScroll = FirstRowTop + rowY * scale - scrollY;
                const float margin = 120f;
                if (centerInScroll < margin)
                    scrollY = Math.Clamp(FirstRowTop + rowY * scale - margin, 0f, maxScroll);
                else if (centerInScroll > ViewportHeight - margin)
                    scrollY = Math.Clamp(FirstRowTop + rowY * scale - (ViewportHeight - margin), 0f, maxScroll);
                else
                    return;

                ApplyScroll();
            }

            private void ApplyScroll()
            {
                float top = FirstRowTop - scrollY;
                cardRow.OffsetTop = top;
                cardRow.OffsetBottom = top;
                if (cardRow.GetParent() is Control parent && parent.Size.X > 0f)
                    cardRow.Position = new Vector2(parent.Size.X * 0.5f, top);

                track.Visible = maxScroll > 0f;
                if (maxScroll <= 0f)
                    return;

                float trackHeight = ViewportHeight - 32f;
                float totalHeight = ViewportHeight + maxScroll;
                float thumbHeight = Math.Max(36f, trackHeight * (ViewportHeight / totalHeight));
                float thumbTop = (trackHeight - thumbHeight) * (scrollY / maxScroll);
                thumb.OffsetTop = thumbTop;
                thumb.OffsetBottom = thumbTop + thumbHeight;
            }
        }
    }

    [HarmonyPatch(typeof(NCardRewardSelectionScreen), nameof(NCardRewardSelectionScreen.DefaultFocusedControl), MethodType.Getter)]
    internal static class FocusFirstCardOnScrollableGrid
    {
        private static void Postfix(Control ____cardRow, Control ____lastFocusedControl, ref Control __result)
        {
            if (____lastFocusedControl == null &&
                ____cardRow.GetChildCount() >= 13 &&
                ____cardRow.GetChildOrNull<Control>(0) is { } first)
            {
                __result = first;
            }
        }
    }
}
