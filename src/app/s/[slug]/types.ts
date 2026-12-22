export type Reward = {
  id: string;
  name: string;
  cost: number;
};

export type Transaction = {
  id: string;
  type: "earn" | "redeem" | "reversal";
  points: number;
  amount_da: number | null;
  reward_id: string | null;
  reward_name: string | null;
  created_at: string;
};

export type CardData = {
  card_code: string;
  name: string;
  shop_name: string;
  balance: number;
  rewards: Reward[];
  transactions: Transaction[];
};
