# Jora Vendor Portal

This portal uses the shared Jora Supabase project for Auth, Database, Realtime, and Storage.

## Local setup

1. Apply `supabase/migrations/0013_vendor_portal.sql` in the shared Supabase SQL Editor.
2. Set the two `VITE_SUPABASE_*` variables in Vercel.
3. Serve this directory from a web server or deploy it over HTTPS.

The retained vendor interface uses Supabase for session restore, shop setup, product management, orders, nearby partners and delivery assignment.
