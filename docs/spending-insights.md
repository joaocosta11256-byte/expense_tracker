# Spending insights

Open them with the Insights button on the dashboard. Everything is worked out by the app when the page loads, from the signed-in user's own entries; nothing is stored or sent anywhere.

- **Period:** the current month is compared up to today with the same days of the months before (all of February when today is the 30th of March). Past months, and the last day of the current one, are compared whole. Entries dated after today don't count as spent. "Today" follows the app's time zone, UTC.
- **Average:** taken over the three months before. A month without any expense is left out, because it is more likely unrecorded than free, and so is the month of the first entry unless it starts on the 1st. At least two months must be left. The page names the months it used.
- **Categories that rose the most:** up to three, each at least 20% and 10 € over its average. There is no percentage when the average is zero.
- **Recurring share:** counts what recurring entries posted, even if the recurring entry itself was deleted since. Regular expenses typed in or imported are not included.
- **Unusual expenses:** up to five, each at least 20 € and three times the median of its category in the six months before. The median hardly moves when one past expense was huge. Categories with fewer than five expenses in those months, and what recurring entries posted, are not checked.
- **End of month estimate:** only for the current month, before its last day: what was spent so far plus the average spent after this day in the months compared. A daily average times the days left would count a rent paid on the 1st over and over. If more than that average is already recorded for later in the month, the recorded amount is used. A recurring entry still to be posted this month only counts through what was spent in those months.
- **Deleted categories:** deleting a category deletes its entries, so past totals and averages change too.
