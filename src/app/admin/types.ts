export type AdminPayment = {
  id: string;
  shop_id: string;
  months: number;
  amount_da: number;
  note: string | null;
  request_id: string;
  recorded_by: string;
  created_at: string;
  voided_at: string | null;
  period_before: string;
  period_after: string;
};

export type AdminShop = {
  shop_id: string;
  shop_name: string;
  shop_slug: string;
  owner_email: string | null;
  paid_until: string;
  trial_started_at?: string | null;
  status: "pending" | "trial" | "active" | "grace" | "expired";
  days_left: number | null;
  invite_token: string | null;
  invite_months: number | null;
  invite_monthly_price_da: number | null;
  payments: AdminPayment[];
  month_total_da: number;
};
