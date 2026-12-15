export const DAILY_SCAN_LIMIT = 100;
export const DAILY_LIMIT_ERROR_MESSAGE = 'daily limit reached, use manual entry';

const dailyUsageCounts = new Map<string, number>();

function dayKey(userId: string, now: Date = new Date()): string {
  const day = now.toISOString().slice(0, 10);
  return `${userId}:${day}`;
}

export function checkAndIncrementDailyLimit(userId: string, now: Date = new Date()): number {
  const key = dayKey(userId, now);
  const current = dailyUsageCounts.get(key) ?? 0;
  if (current >= DAILY_SCAN_LIMIT) {
    throw new Error(DAILY_LIMIT_ERROR_MESSAGE);
  }
  const next = current + 1;
  dailyUsageCounts.set(key, next);
  return next;
}

export function resetDailyLimitsForTest(): void {
  dailyUsageCounts.clear();
}
