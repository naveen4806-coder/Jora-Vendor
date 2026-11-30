# Publish Jora Vendor

Apply the shared Supabase migration and set Vercel environment variables before deployment. Do not commit `.env` files.

```powershell
git add -A
git commit -m "Migrate vendor portal to Supabase"
git pull --rebase origin main
git push origin main
```
