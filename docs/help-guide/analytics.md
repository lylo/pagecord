---
title: "Analytics"
published: true
published_at: 2025-12-18T16:39:14+00:00
---

Premium feature. See which of your posts are pages are most popular with privacy-focused analytics.

## Viewing your analytics

Click **Analytics** in your dashboard to see your page views.

## What you can see

- **Page views** – Total views for the selected period
- **Chart** – Visual breakdown of views over time
- **Top posts** – Your most-viewed content
- **Traffic sources** – Where your visitors are coming from
- **Countries** – Geographic breakdown of your audience

## Time periods

Switch between different views:

- **Day** – Hour-by-hour breakdown
- **Month** – Day-by-day breakdown
- **Year** – Month-by-month breakdown

Use the arrows to navigate to previous periods, or click **Today** to jump back to the current period. Click the date icon to select a specific day to view.

## Traffic sources

The traffic sources list shows where your visitors are coming from, ranked by popularity. This includes search engines, social media, and external sites linking to your posts.

Direct traffic includes both typed URLs and visits from sources that don't pass referrer data, such as email clients, certain apps, and privacy-focused browsers.

Traffic source data is available from January 2026 onwards.

## Countries

See which countries your visitors are coming from. Country data is determined using Cloudflare's geolocation headers when available, with a fallback to the [DB-IP](https://db-ip.com) Lite database. Both are local lookups that don't share any visitor data with third parties.

## Privacy-focused

Pagecord analytics are designed with privacy in mind:

- No cookies
- No tracking scripts
- No personal data collected
- Unique visitors are counted using a hash of their IP address, browser and the date, mixed with a private key. It changes every day, and the IP address itself is never stored with it

Your readers' privacy is respected while you still get useful insights about your blog's performance.

## Excluding your own visits

Your own visits to your blog are counted like anyone else's until you tell a browser to stop. Click **Stop counting my visits** on your Analytics page, and your blog opens with a short message confirming it.

If you've closed that link on your Analytics page, or would rather do it by hand, add `#pagecord-ignore-my-visits` to your blog's address and visit it once:

```
https://yourblog.pagecord.com/#pagecord-ignore-my-visits
```

To be counted again, visit with `#pagecord-count-my-visits` instead.

The setting is saved in the browser, so:

- Do it once in each browser and on each device you use
- Do it again if you clear your browsing data or move your blog to a custom domain
- Private windows are still counted
- Safari forgets the setting if you go about a week without visiting your blog, so do it again if your own visits reappear
- Views that were already counted stay in your analytics

## Using your own analytics

Already using Plausible, Fathom or something else? You can add their tracking script to your blog with [custom code](custom-code.md).

