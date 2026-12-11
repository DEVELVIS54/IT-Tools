/** Formatage d'un montant en FCFA : 189000 -> "189 000 FCFA". */
export function formatFcfa(amount: number | null | undefined): string {
  if (amount === null || amount === undefined) {
    return '—';
  }
  return amount.toLocaleString('fr-FR').replace(/ /g, ' ') + ' FCFA';
}
