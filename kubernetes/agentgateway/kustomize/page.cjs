// Give each isolated browser a local page without fetching an external site.
exports.default = async ({ page }) => {
  await page.setContent('<label><input id="approve" type="checkbox">Approve request</label>')
}
