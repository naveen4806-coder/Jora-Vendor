# Jora Vendor Supabase migration

The checkout contains no Mongo export, URI, or live database credentials, so no data migration script can be safely created or run.

| Legacy collection | Supabase table | Relationship / notes |
| --- | --- | --- |
| `vendor_profiles` | `profiles` | Auth UUID is the profile primary key; `role = vendor`. |
| `shops` | `vendors` and existing `shops` | `vendors.owner_id` is the authenticated vendor; `shop_id` preserves compatibility with the shared customer catalogue. |
| `products` | `products` | Existing UUID product ID; `shop_id` belongs to the vendor's shop. |
| `orders` | `orders`, `order_items` | `vendor_id` scopes vendor access; items are read-only to the vendor. |
| `delivery_partners` | `delivery_partner_presence`, `partner_locations` | Presence/location is readable only for the vendor's active orders. |
| `vendor_settlements` | `vendor_settlements` | Private vendor-owned settlement information. |
| `vendor_galleries` | Storage bucket `product-images` | Product image paths belong below `<vendor-id>/`. |
| notifications / complaints | `notifications`, `complaints`, `complaint_replies` | Realtime-enabled vendor-scoped records. |

The legacy REST calls and browser JWT storage are replaced by Supabase Auth, tables, RPCs, Storage, and Realtime in `supabase-adapter.js`.
