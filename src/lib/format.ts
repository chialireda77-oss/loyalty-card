export function formatDate(iso: string) {
  const match = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})/.exec(iso);
  if (!match) return "";
  let year = Number(match[1]);
  let month = Number(match[2]);
  let day = Number(match[3]);
  let hours = Number(match[4]) + 1;
  const minutes = match[5];
  if (hours >= 24) {
    hours -= 24;
    day += 1;
    const leap = (year % 4 === 0 && year % 100 !== 0) || year % 400 === 0;
    const daysInMonth = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    if (day > daysInMonth[month - 1]) {
      day = 1;
      month += 1;
      if (month > 12) {
        month = 1;
        year += 1;
      }
    }
  }
  const pad = (value: number) => String(value).padStart(2, "0");
  return `${pad(day)}/${pad(month)} ${pad(hours)}:${minutes}`;
}
