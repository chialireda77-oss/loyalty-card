import type { SupabaseClient } from "@supabase/supabase-js";

export type RawTransaction = {
  id: string;
  type: "earn" | "redeem" | "reversal";
  points: number;
  amount_da: number | null;
  reward_id: string | null;
  staff_id: string;
  reverses_id: string | null;
  card_id: string;
  created_at: string;
};

export type TransactionRow = RawTransaction & {
  card_name: string;
  reward_name: string | null;
  reversed: boolean;
};

export async function loadTransactionRows(
  supabase: SupabaseClient,
): Promise<TransactionRow[]> {
  const { data, error } = await supabase
    .from("point_transactions")
    .select(
      "id, type, points, amount_da, reward_id, staff_id, reverses_id, card_id, created_at",
    )
    .order("created_at", { ascending: false })
    .limit(30);
  if (error) throw new Error(error.message);

  const rows = (data ?? []) as RawTransaction[];
  const cardIds = [...new Set(rows.map((row) => row.card_id))];
  const rewardIds = [
    ...new Set(
      rows
        .map((row) => row.reward_id)
        .filter((id): id is string => Boolean(id)),
    ),
  ];

  const [cardsResult, rewardsResult] = await Promise.all([
    cardIds.length > 0
      ? supabase.from("cards").select("id, name").in("id", cardIds)
      : Promise.resolve({ data: [] }),
    rewardIds.length > 0
      ? supabase.from("rewards").select("id, name").in("id", rewardIds)
      : Promise.resolve({ data: [] }),
  ]);

  const cardNames = new Map<string, string>();
  for (const item of (cardsResult.data ?? []) as {
    id: string;
    name: string;
  }[]) {
    cardNames.set(item.id, item.name);
  }

  const rewardNames = new Map<string, string>();
  for (const item of (rewardsResult.data ?? []) as {
    id: string;
    name: string;
  }[]) {
    rewardNames.set(item.id, item.name);
  }

  const reversedIds = new Set(
    rows
      .map((row) => row.reverses_id)
      .filter((id): id is string => Boolean(id)),
  );

  return rows.map((row) => ({
    ...row,
    card_name: cardNames.get(row.card_id) ?? "Carte",
    reward_name: row.reward_id ? (rewardNames.get(row.reward_id) ?? null) : null,
    reversed: reversedIds.has(row.id),
  }));
}
