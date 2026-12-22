const MESSAGES: Record<string, string> = {
  shop_not_found: "Boutique introuvable.",
  card_not_found: "Aucune carte trouvée pour cette boutique.",
  not_authorized: "Votre session a expiré. Reconnectez-vous.",
  invalid_name: "Votre nom doit contenir entre 1 et 60 caractères.",
  invalid_redeem_token: "Ce code n’est pas valide.",
  redeem_token_used: "Ce code a déjà été utilisé.",
  redeem_token_expired: "Ce code a expiré.",
};

export const NETWORK_ERROR =
  "Impossible de contacter le serveur. Vérifiez votre connexion et réessayez.";

export function frenchError(message?: string | null) {
  const code = message?.trim();
  return (code && MESSAGES[code]) || "Une erreur est survenue. Réessayez.";
}
