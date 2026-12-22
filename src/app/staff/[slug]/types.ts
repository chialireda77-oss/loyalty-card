export type StaffRole = "owner" | "cashier";

export type Shop = {
  id: string;
  name: string;
  slug: string;
  da_per_point: number;
  max_order_da: number;
  min_earn_interval_minutes: number;
  created_at?: string;
};

export type Reward = {
  id: string;
  shop_id?: string;
  name: string;
  cost: number;
  active: boolean;
  created_at?: string;
};

export type StaffMember = {
  id: string;
  user_id: string;
  email: string;
  role: StaffRole;
  active: boolean;
  created_at?: string;
};

export type RedeemLookup = {
  token: string;
  name: string;
  balance: number;
  rewards: { id: string; name: string; cost: number }[];
};

export type Subscription = {
  paid_until: string;
  status: "trial" | "active" | "grace" | "expired";
  days_left: number;
};
