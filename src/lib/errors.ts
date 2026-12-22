const MESSAGES: Record<string, string> = {
  shop_not_found: "Boutique introuvable.",
  card_not_found: "Carte introuvable. Vérifiez le code.",
  not_authorized: "Accès refusé. Reconnectez-vous ou vérifiez vos droits.",
  invalid_name: "Votre nom doit contenir entre 1 et 60 caractères.",
  invalid_redeem_token: "Ce code de retrait n’est pas valide.",
  redeem_token_used: "Ce code a déjà été utilisé.",
  redeem_token_expired: "Ce code a expiré.",
  own_card: "Vous ne pouvez pas utiliser votre propre carte.",
  invalid_amount: "Saisissez un montant valide en DA.",
  amount_too_small: "Le montant est trop petit pour rapporter au moins 1 point.",
  amount_exceeds_max_order:
    "Le montant dépasse le maximum autorisé pour cette boutique.",
  earn_too_soon:
    "Une transaction a déjà été enregistrée récemment pour cette carte. Réessayez plus tard.",
  request_id_conflict:
    "Cette opération a déjà été enregistrée différemment. Réessayez.",
  invalid_request_id: "Requête invalide. Réessayez.",
  reward_not_found: "Récompense introuvable.",
  reward_inactive: "Cette récompense n’est plus disponible.",
  insufficient_balance: "Le client n’a pas assez de points.",
  transaction_not_found: "Transaction introuvable.",
  cannot_reverse_reversal: "Une annulation ne peut pas être annulée.",
  already_reversed: "Cette transaction a déjà été annulée.",
  not_own_transaction: "Vous ne pouvez annuler que vos propres transactions.",
  reversal_window_expired:
    "Une transaction ne peut être annulée que dans les 10 minutes suivant son enregistrement.",
  would_go_negative:
    "Impossible d’annuler : le solde du client deviendrait négatif.",
  user_not_found:
    "Aucun compte trouvé avec cet email. La personne doit d’abord se connecter avec Google.",
  already_staff: "Cette personne fait déjà partie de l’équipe.",
  staff_not_found: "Membre de l’équipe introuvable.",
  cannot_deactivate_owner: "Le propriétaire ne peut pas être désactivé.",
  cannot_change_owner: "Le propriétaire ne peut pas être modifié.",
  invalid_email: "Saisissez une adresse email valide.",
  invalid_input: "Données invalides.",
  subscription_expired:
    "L’abonnement de la boutique a expiré. L’ajout de points est bloqué.",
  payment_not_found: "Paiement introuvable.",
  payment_already_voided: "Ce paiement a déjà été annulé.",
  not_latest_payment: "Seul le dernier paiement non annulé peut être annulé.",
  invalid_slug:
    "L’identifiant doit contenir 3 à 40 caractères : lettres minuscules, chiffres et tirets.",
  slug_taken: "Cet identifiant est déjà utilisé.",
  invite_not_found: "Aucune invitation propriétaire pour cette boutique.",
  invite_claimed: "Ce propriétaire a déjà activé son compte.",
  shop_not_started:
    "Cette boutique n’est pas encore active : son propriétaire doit d’abord se connecter.",
  invalid_link: "Ce lien d’invitation n’est pas valide.",
};

export const NETWORK_ERROR =
  "Impossible de contacter le serveur. Vérifiez votre connexion et réessayez.";

export function isKnownErrorCode(message?: string | null) {
  const code = message?.trim();
  return Boolean(code && MESSAGES[code]);
}

export function frenchError(message?: string | null) {
  const code = message?.trim();
  return (code && MESSAGES[code]) || "Une erreur est survenue. Réessayez.";
}
