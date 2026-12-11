/** Format de réponse unique de l'API Laravel. */
export interface ApiResponse<T> {
  data: T;
  message: string | null;
  errors: Record<string, string[]> | null;
}
