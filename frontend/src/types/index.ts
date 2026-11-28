export interface Party {
  id?: number;
  party_name: string;
  party_code?: string | null;
  address: string;
  address_line_2?: string | null;
  address_line_3?: string | null;
  city: string;
  state: string;
  mobile_no?: string | null;
  landline?: string | null;
  email?: string | null;
  gst_no?: string | null;
  notes?: string | null;
  party_name_gu?: string | null;
  address_gu?: string | null;
  address_line_2_gu?: string | null;
  address_line_3_gu?: string | null;
  city_gu?: string | null;
  state_gu?: string | null;
  route?: string | null;
  route_1?: string | null;
  route_2?: string | null;
  route_3?: string | null;
  route_1_gu?: string | null;
  route_2_gu?: string | null;
  route_3_gu?: string | null;
  latitude?: number | null;
  longitude?: number | null;
  geofence_radius_meters?: number;
  geofence_set_at?: string | null;
  drug_licenses?: string | null;
  client_uuid?: string;
  is_active?: boolean;
  created_at?: string;
}

export interface SenderSettings {
  business_name: string;
  address: string;
  city: string;
  state: string;
  mobile: string;
  landline?: string | null;
  email?: string | null;
  gst_no?: string | null;
}

export interface AppSettings {
  default_envelope_size: string;
  default_orientation: string;
  default_copies: number;
  default_printer: string;
  margin_top_mm: number;
  margin_left_mm: number;
  margin_right_mm: number;
  margin_bottom_mm: number;
  scale_percent: number;
  envelopes_per_page: number;
  show_header: boolean;
  show_footer: boolean;
  show_barcode: boolean;
  show_case_number: boolean;
  show_weight: boolean;
  show_mobile: boolean;
  show_party_code: boolean;
  show_date: boolean;
  show_gst: boolean;
  show_pan: boolean;
  gemini_api_key?: string;
  openai_api_key?: string;
  default_language?: 'en' | 'gu';
  envelope_template_format?: 'attachment_pdf' | 'marg_grid_22';
  auto_backup_enabled?: boolean;
  auto_backup_time?: string;
  rclone_remote_name?: string;
  rclone_backup_path?: string;
  last_backup_time?: string;
  last_backup_status?: string;
  iv_fluids_json?: string;
  iv_volumes_json?: string;
  google_sheets_api_key?: string;
  google_sheet_id?: string;
  google_sheet_sync_interval_minutes?: number;
  google_oauth_client_id?: string;
  server_auto_update_enabled?: boolean;
  server_update_interval_minutes?: number;
  server_update_branch?: string;
  server_zero_downtime_update?: boolean;
  server_skip_unchanged_deps?: boolean;
  server_recycle_mode?: string;
  server_recycle_memory_mb?: number;
  server_recycle_time?: string;
  server_tunnel_mode?: string;
  server_emergency_poll_seconds?: number;
  server_dashboard_refresh_seconds?: number;
  server_log_max_mb?: number;
}

export interface RouteBatchUpdateItem {
  id?: number;
  party_code?: string;
  route_1?: string;
  route_2?: string;
  route_3?: string;
  route_1_gu?: string;
  route_2_gu?: string;
  route_3_gu?: string;
  latitude?: number | null;
  longitude?: number | null;
}

export interface RouteSyncErrorItem {
  row: number;
  party_code?: string;
  party_name: string;
  route_1?: string;
  route_2?: string;
  route_3?: string;
  reason: string;
}

export interface GoogleSheetsSyncResult {
  success: boolean;
  spreadsheet_id: string;
  sheet_title?: string;
  total_rows: number;
  updated_count: number;
  not_found: string[];
  not_found_count: number;
  message: string;
  errors_count?: number;
  errors?: RouteSyncErrorItem[];
}


export interface CaseItem {
  case_number: number;
  case_total: number;
  weight: number;
  barcode_value?: string;
}

export interface CaseBreakdownItem {
  title?: string;
  type: string; // 'CASE' | 'NS CASE' | 'RL CASE' | 'DNS CASE' | 'METRO CASE' | 'PARCEL BAG' | custom fluid | item name
  volume?: string; // '100ML' | '250ML' | '500ML' | '1LTR' | 'PCS' | 'PSC (PIECES)' | custom
  qty: number;
}

export interface Item {
  id: number;
  item_code: string;
  item_name: string;
  unit?: string | null;
  company?: string | null;
  mrp?: number | null;
  sales_price?: number | null;
  cost_price?: number | null;
  stock_qty?: number | null;
  packing?: string | null;
  rack_no?: string | null;
  is_active?: boolean;
  created_at?: string;
}

export interface ItemsResponse {
  total: number;
  limit: number;
  offset: number;
  items: Item[];
}

export interface ItemCaseEntry {
  id: string;
  itemId?: number;
  itemCode?: string;
  itemName: string;
  volume: string;
  qty: number;
  unit?: string | null;
  company?: string | null;
  mrp?: number | null;
  stockQty?: number | null;
}

export interface UnprintedPartyItem extends Party {
  printed_today: boolean;
}

export interface PrintJob {
  id: number;
  job_number: string;
  party_id?: number | null;
  party_name: string;
  party_code?: string | null;
  address: string;
  address_line_2?: string | null;
  address_line_3?: string | null;
  city: string;
  state: string;
  mobile?: string | null;
  parcel_type: string;
  total_cases: number;
  total_weight: number;
  envelope_size: string;
  printer_name: string;
  status: string;
  case_breakdown_json?: string | null;
  delivery_boy_name?: string | null;
  driver_name?: string | null;
  delivery_route?: string | null;
  delivery_status?: string | null;
  pod_signature?: string | null;
  pod_photo?: string | null;
  pod_notes?: string | null;
  payment_mode?: 'cash' | 'cheque' | 'upi' | 'credit' | string;
  cash_collected?: number;
  cheque_no?: string | null;
  cheque_amount?: number;
  upi_amount?: number;
  return_boxes?: number;
  receiver_name?: string | null;
  delivered_at?: string | null;
  client_uuid?: string | null;
  template_format?: 'attachment_pdf' | 'marg_grid_22';
  language?: 'en' | 'gu';
  party_name_gu?: string | null;
  address_gu?: string | null;
  address_line_2_gu?: string | null;
  address_line_3_gu?: string | null;
  city_gu?: string | null;
  state_gu?: string | null;
  created_at: string;
  created_by?: string;
  cases_count?: number;
}

export interface DriverStop {
  id: number;
  job_number: string;
  party_id?: number | null;
  party_name: string;
  party_name_gu?: string | null;
  address: string;
  address_line_2?: string | null;
  address_line_3?: string | null;
  city: string;
  state: string;
  mobile?: string | null;
  mobile_no?: string | null;
  sequence?: number;
  total_cases: number;
  case_breakdown?: CaseBreakdownItem[];
  driver_name?: string | null;
  delivery_route?: string | null;
  delivery_status: 'Pending' | 'Delivered' | string;
  delivered_by?: string | null;
  pod_signature?: string | null;
  pod_photo?: string | null;
  pod_notes?: string | null;
  payment_mode?: 'cash' | 'cheque' | 'upi' | 'credit' | string;
  cash_collected?: number;
  cheque_no?: string | null;
  cheque_amount?: number;
  upi_amount?: number;
  return_boxes?: number;
  receiver_name?: string | null;
  delivered_at?: string | null;
  created_at?: string | null;
  latitude?: number | null;
  longitude?: number | null;
  geofence_radius_meters?: number;
  delivered_latitude?: number | null;
  delivered_longitude?: number | null;
  distance_from_geofence_meters?: number | null;
  geofence_verified?: boolean | null;
  distance_km?: number | null;
  distance_meters?: number | null;
  estimated_minutes?: number | null;
}

export interface PODSubmission {
  id?: number;
  job_id: number;
  delivered_by?: string | null;
  pod_signature?: string | null;
  pod_photo?: string | null;
  pod_notes?: string | null;
  payment_mode?: 'cash' | 'cheque' | 'upi' | 'credit' | string;
  cash_collected?: number;
  cheque_no?: string | null;
  cheque_amount?: number;
  upi_amount?: number;
  return_boxes?: number;
  receiver_name?: string | null;
  delivered_at?: string | null;
  client_uuid?: string | null;
  delivered_latitude?: number | null;
  delivered_longitude?: number | null;
  accuracy_meters?: number | null;
  pin_shop_geofence?: boolean;
}

export interface PartyGeofenceUpdatePayload {
  latitude: number;
  longitude: number;
  radius_meters?: number;
}

export interface TranslatePartyResponse {
  success: boolean;
  party_name_gu: string;
  address_gu: string;
  address_line_2_gu?: string;
  address_line_3_gu?: string;
  city_gu: string;
  state_gu: string;
  raw_translation?: Record<string, string>;
}

export interface ParseMargTextResponse {
  success: boolean;
  data: {
    party_name?: string;
    party_code?: string;
    address?: string;
    city?: string;
    state?: string;
    mobile?: string;
    gst_no?: string;
    cases_breakdown?: CaseBreakdownItem[];
    total_cases?: number;
  };
}

export interface DispatchSummaryJob {
  id: number;
  job_number: string;
  party_id?: number | null;
  party_name: string;
  party_name_gu?: string | null;
  party_code?: string | null;
  city: string;
  city_gu?: string | null;
  address_gu?: string | null;
  state: string;
  mobile?: string | null;
  total_cases: number;
  case_breakdown?: CaseBreakdownItem[];
  delivery_boy_name?: string | null;
  driver_name?: string | null;
  delivery_route?: string | null;
  status: string;
  delivery_status?: string | null;
  delivered_by?: string | null;
  delivered_at?: string | null;
  pod_notes?: string | null;
  created_at?: string;
}

export interface DispatchSummaryData {
  date: string;
  total_parties: number;
  total_packages: number;
  delivered_parties?: number;
  delivered_cases?: number;
  pending_parties?: number;
  pending_cases?: number;
  breakdown_totals: Record<string, number>;
  available_delivery_boys: string[];
  available_routes: string[];
  dispatches: DispatchSummaryJob[];
}

export interface PrintJobDetails extends PrintJob {
  gst_no?: string | null;
  orientation: string;
  envelopes_per_page: number;
  sender: SenderSettings;
  cases: {
    id: number;
    case_number: number;
    case_total: number;
    weight: number;
    barcode_value: string;
    status: string;
  }[];
}

export interface DashboardData {
  metrics: {
    total_parties: number;
    total_envelopes_printed: number;
    total_cases: number;
    print_jobs: number;
    todays_prints: number;
  };
  print_summary: {
    printed: number;
    pending: number;
    failed: number;
  };
  trend: {
    labels: string[];
    data: number[];
  };
  recent_activity: {
    id: number;
    job_number: string;
    party_name: string;
    time: string;
    action: string;
    status: string;
    cases: number;
    weight: string;
  }[];
}

export interface ImportedRow {
  row_index: number;
  party_name: string;
  party_code?: string;
  route?: string;
  address: string;
  address_line_2?: string;
  address_line_3?: string;
  city: string;
  state: string;
  mobile_no?: string;
  landline?: string;
  email?: string;
  gst_no?: string;
  notes?: string;
  errors: string[];
  warnings: string[];
  is_already_exists?: boolean;
  match_reason?: string;
  status: 'valid' | 'warning' | 'error' | 'already_exists' | 'new';
}

export interface ImportValidationResult {
  total_rows: number;
  valid_count: number;
  warning_count: number;
  error_count: number;
  already_exists_count?: number;
  new_count?: number;
  valid_rows: ImportedRow[];
  warning_rows: ImportedRow[];
  error_rows: ImportedRow[];
  already_exists_rows?: ImportedRow[];
  all_preview_rows?: ImportedRow[];
}

export interface ConfirmImportPayload {
  rows: any[];
  skip_warnings?: boolean;
  duplicate_action?: 'skip' | 'update' | 'allow';
  filename?: string;
  file_size?: number;
  sheet_name?: string;
}

export interface ImportConfirmationResult {
  imported: number;
  skipped: number;
  updated?: number;
  duplicates: number;
  errors: number;
  skipped_parties?: { row_index?: number; party_name: string; party_code?: string; reason?: string }[];
  updated_parties?: { party_name: string; party_code?: string; status?: string }[];
  import_job_id?: number;
}

export interface BigBrainUiControlResult {
  status: 'optimal' | 'warning' | 'dense';
  recommended_template: 'attachment_pdf' | 'marg_grid_22';
  recommended_scale_percent: number;
  recommended_envelopes_per_page: number;
  density_score: number;
  headline: string;
  recommendation: string;
  layout_tips: string[];
  ai_model: string;
}

export interface BigBrainDashboardInsights {
  daily_status_summary: string;
  efficiency_score: number;
  route_highlights: string[];
  actionable_suggestions: string[];
  driver_coordination_note: string;
  ai_model: string;
}

export interface BigBrainChatMessage {
  role: 'user' | 'assistant' | 'system';
  content: string;
  timestamp?: string;
  model?: string;
  notice?: string;
}

export interface DualBrainStatus {
  status: string;
  architecture: string;
  big_brain: {
    role: string;
    provider: string;
    status: string;
    primary_model: string;
    fallback_model: string;
    masked_key: string;
    configured: boolean;
  };
  small_brains: {
    role: string;
    provider: string;
    status: string;
    primary_model: string;
    available_models: string[];
    key_pool_count: number;
    keys: string[];
    background_translator?: any;
    capabilities: string[];
  };
}

export interface LiveUserLocation {
  username: string;
  full_name: string;
  role: string;
  latitude: number;
  longitude: number;
  accuracy?: number;
  battery?: number;
  speed?: number;
  updated_at: string;
  timestamp: number;
}

// --- ANTIGRAVITY 2.0 FLEET & TELEMETRY TYPES ---

export interface FleetVehicle {
  id: number;
  vehicle_number: string;
  model: string;
  vehicle_type: 'bike' | 'van' | 'truck' | 'auto';
  fuel_type: string;
  fuel_capacity_liters: number;
  odometer_km: number;
  driver_id?: number | null;
  driver_name?: string | null;
  configured_status: string;
  live_status: 'moving' | 'stopped' | 'idle' | 'stale' | 'offline' | 'maintenance' | 'inactive';
  last_latitude?: number | null;
  last_longitude?: number | null;
  last_speed_kmh: number;
  last_speed_type: 'measured' | 'estimated';
  last_heading?: number | null;
  last_battery_pct?: number | null;
  last_telemetry_at?: string | null;
  created_at?: string | null;
  updated_at?: string | null;
}

export interface TripStopItem {
  id: number;
  party_id?: number | null;
  party_name: string;
  party_code?: string | null;
  address?: string | null;
  latitude?: number | null;
  longitude?: number | null;
  sequence_number: number;
  status: 'pending' | 'arrived' | 'delivered' | 'failed' | 'skipped';
  arrival_time?: string | null;
  departure_time?: string | null;
  cash_collected: number;
  pod_signature?: boolean;
  pod_photo?: boolean;
  failure_reason?: string | null;
}

export interface FleetTrip {
  id: number;
  trip_number: string;
  vehicle_id?: number | null;
  vehicle_number?: string | null;
  driver_id?: number | null;
  driver_name?: string | null;
  route_name?: string | null;
  status: 'active' | 'completed' | 'cancelled';
  start_odometer_km: number;
  end_odometer_km?: number | null;
  total_distance_km: number;
  started_at?: string | null;
  completed_at?: string | null;
  total_stops: number;
  completed_stops?: number;
  delivered_stops?: number;
  failed_stops?: number;
  total_cash_collected?: number;
  current_latitude?: number | null;
  current_longitude?: number | null;
  current_speed_kmh?: number;
  stops?: TripStopItem[];
}

export interface FleetAlertItem {
  id: number;
  alert_type: 'overspeed' | 'idle' | 'route_deviation' | 'low_battery' | 'panic';
  severity: 'info' | 'warning' | 'critical';
  vehicle_id?: number | null;
  vehicle_number?: string | null;
  driver_name?: string | null;
  trip_id?: number | null;
  message: string;
  latitude?: number | null;
  longitude?: number | null;
  speed_kmh?: number | null;
  resolved: boolean;
  resolved_by?: string | null;
  resolved_at?: string | null;
  created_at?: string | null;
}

export interface ReplayPoint {
  lat: number;
  lng: number;
  speed_kmh: number;
  speed_type: string;
  heading: number;
  battery?: number | null;
  timestamp?: string | null;
  time_epoch: number;
}

export interface TripReplayData {
  trip_id: number;
  trip_number: string;
  driver_name?: string | null;
  vehicle_number?: string | null;
  points: ReplayPoint[];
  stops: {
    id: number;
    party_name: string;
    lat?: number | null;
    lng?: number | null;
    status: string;
    sequence: number;
  }[];
  total_points: number;
}

export interface FuelLogRecord {
  id: number;
  vehicle_id: number;
  vehicle_number: string;
  driver_name?: string | null;
  fuel_liters: number;
  cost_total: number;
  odometer_km: number;
  fuel_station?: string | null;
  bill_number?: string | null;
  receipt_photo: boolean;
  logged_at?: string | null;
}

export interface MaintenanceLogRecord {
  id: number;
  vehicle_id: number;
  vehicle_number: string;
  service_type: string;
  odometer_km: number;
  cost: number;
  service_center?: string | null;
  service_date?: string | null;
  next_due_km?: number | null;
  next_due_date?: string | null;
  notes?: string | null;
}

export interface FleetSummaryKPI {
  total_vehicles: number;
  active_vehicles: number;
  active_trips: number;
  today_distance_km: number;
  total_stops_today: number;
  delivered_stops_today: number;
  failed_stops_today: number;
  pending_stops_today: number;
  total_cash_today: number;
  unresolved_alerts: number;
  fuel_liters_today: number;
  timestamp: string;
}
