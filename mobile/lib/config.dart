const bool useLocal = bool.fromEnvironment(
  'USE_LOCAL',
  defaultValue: false,
);

const String baseUrl = useLocal
    ? 'http://127.0.0.1:5000/api'
    : 'https://campus-barta-api.onrender.com/api';

const String supabaseUrl = useLocal
    ? 'http://127.0.0.1:54321'
    : 'https://pfaqexfjctjymlpcgyyh.supabase.co';

const String supabaseAnonKey = useLocal
    ? 'sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH'
    : 'sb_publishable_0mc-9o-2QpIH76BnDqK1mg_pgCPeiGL';