const IN_APP_BROWSER =
  /Instagram|FBAN|FBAV|FB_IAB|FBIOS|Messenger|musical_ly|TikTok|Bytedance|trill/i;

export function isInAppBrowser(userAgent: string) {
  return IN_APP_BROWSER.test(userAgent);
}
