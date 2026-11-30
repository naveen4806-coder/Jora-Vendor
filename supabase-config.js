/* Browser-safe Supabase configuration. The publishable key is intentionally public. */
(function () {
  var url = 'https://qzdyxoyuollyfrknycyv.supabase.co';
  var key = 'sb_publishable_6cE0yDLJaCSlVCVgP0TrZg_6MFld0ED';
  if (!window.supabase) throw new Error('Supabase client library failed to load.');
  window.JoraSupabase = window.supabase.createClient(url, key, {
    auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true }
  });
}());
