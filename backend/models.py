import datetime
from sqlalchemy import (
    Column, Integer, String, Text, Float, Boolean, DateTime, ForeignKey
)
from sqlalchemy.orm import declarative_base, relationship

Base = declarative_base()

class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    username = Column(String(100), unique=True, nullable=False, index=True)
    password_hash = Column(String(255), nullable=False)
    role = Column(String(50), nullable=False, default="employee") # super_admin, admin, employee
    permissions = Column(Text, nullable=True) # JSON list of features
    full_name = Column(String(150), default="Administrator")
    email = Column(String(150), unique=True, nullable=True, index=True)
    google_id = Column(String(100), unique=True, nullable=True, index=True)
    avatar_url = Column(String(500), nullable=True)
    device_controls_json = Column(Text, nullable=True)
    is_active = Column(Boolean, default=True)
    created_at = Column(DateTime, default=datetime.datetime.utcnow)


class Party(Base):
    __tablename__ = "parties"

    id = Column(Integer, primary_key=True, index=True)
    party_name = Column(String(200), nullable=False, index=True)
    party_code = Column(String(50), nullable=True, index=True)
    address = Column(Text, nullable=False)
    address_line_2 = Column(Text, nullable=True)
    address_line_3 = Column(Text, nullable=True)
    city = Column(String(100), nullable=False, index=True)
    state = Column(String(100), nullable=False, index=True)
    mobile_no = Column(String(50), nullable=True, index=True)
    landline = Column(String(50), nullable=True)
    email = Column(String(100), nullable=True)
    gst_no = Column(String(50), nullable=True)
    notes = Column(Text, nullable=True)
    party_name_gu = Column(String(200), nullable=True)
    address_gu = Column(Text, nullable=True)
    address_line_2_gu = Column(Text, nullable=True)
    address_line_3_gu = Column(Text, nullable=True)
    city_gu = Column(String(100), nullable=True)
    state_gu = Column(String(100), nullable=True)
    route = Column(String(100), nullable=True, index=True)
    route_1 = Column(String(100), nullable=True, index=True) # Primary Route 1
    route_2 = Column(String(100), nullable=True, index=True) # Secondary Route 2
    route_3 = Column(String(100), nullable=True, index=True) # Third Route 3
    route_1_gu = Column(String(100), nullable=True) # Primary Route 1 Gujarati
    route_2_gu = Column(String(100), nullable=True) # Secondary Route 2 Gujarati
    route_3_gu = Column(String(100), nullable=True) # Third Route 3 Gujarati
    
    # Geofence location boundaries
    latitude = Column(Float, nullable=True)
    longitude = Column(Float, nullable=True)
    geofence_radius_meters = Column(Integer, default=75) # Safety zone radius in meters (default 75m)
    geofence_set_at = Column(DateTime, nullable=True)

    # Optional Drug Licenses (JSON list of license strings)
    drug_licenses = Column(Text, nullable=True)

    is_active = Column(Boolean, default=True)
    created_at = Column(DateTime, default=datetime.datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.datetime.utcnow, onupdate=datetime.datetime.utcnow)

    # Relationships
    print_jobs = relationship("PrintJob", back_populates="party", cascade="all, delete-orphan")


class SenderSettings(Base):
    __tablename__ = "sender_settings"

    id = Column(Integer, primary_key=True, index=True)
    business_name = Column(String(200), nullable=False, default="SHREEJI 7")
    address = Column(Text, nullable=False, default="DAHEGAM")
    city = Column(String(100), nullable=False, default="DAHEGAM")
    state = Column(String(100), nullable=False, default="GUJARAT")
    mobile = Column(String(50), nullable=False, default="9924544283")
    landline = Column(String(50), nullable=True)
    email = Column(String(100), nullable=True, default="contact@shreeji7.com")
    gst_no = Column(String(50), nullable=True)
    is_default = Column(Boolean, default=True)
    updated_at = Column(DateTime, default=datetime.datetime.utcnow, onupdate=datetime.datetime.utcnow)


class AppSettings(Base):
    __tablename__ = "app_settings"

    id = Column(Integer, primary_key=True, index=True)
    default_envelope_size = Column(String(50), default="A4") # DL, DL Long, A4, A5, Custom
    default_orientation = Column(String(20), default="Landscape") # Landscape, Portrait
    default_copies = Column(Integer, default=1)
    default_printer = Column(String(100), default="Microsoft Print to PDF")
    margin_top_mm = Column(Float, default=15.0)
    margin_left_mm = Column(Float, default=3.0)
    margin_right_mm = Column(Float, default=3.0)
    margin_bottom_mm = Column(Float, default=10.0)
    scale_percent = Column(Integer, default=100)
    envelopes_per_page = Column(Integer, default=2) # 1, 2, 4
    
    # Template display toggles
    show_header = Column(Boolean, default=True)
    show_footer = Column(Boolean, default=False)
    show_barcode = Column(Boolean, default=True)
    show_case_number = Column(Boolean, default=True)
    show_weight = Column(Boolean, default=True)
    show_mobile = Column(Boolean, default=True)
    show_party_code = Column(Boolean, default=True)
    show_date = Column(Boolean, default=False)
    show_gst = Column(Boolean, default=False)
    show_pan = Column(Boolean, default=False)
    gemini_api_key = Column(String(200), default="")
    openai_api_key = Column(String(255), default="")
    default_language = Column(String(10), default="en") # en or gu
    envelope_template_format = Column(String(50), default="attachment_pdf") # attachment_pdf or marg_grid_22

    # Rclone Auto Cloud Backup Settings
    auto_backup_enabled = Column(Boolean, default=True)
    auto_backup_time = Column(String(10), default="20:00") # 8:00 PM default
    rclone_remote_name = Column(String(100), default="gdrive")
    rclone_backup_path = Column(String(200), default="MARG_Backups")
    last_backup_time = Column(DateTime, nullable=True)
    last_backup_status = Column(String(255), nullable=True)
    iv_fluids_json = Column(Text, nullable=True, default='["NS", "RL", "DNS", "METRO"]')
    iv_volumes_json = Column(Text, nullable=True, default='["100ML", "250ML", "500ML", "1LTR"]')
    google_sheets_api_key = Column(String(200), default="AIzaSyBqmmiMRBWeV1s7Kpie1DlE6HIHKSnVuLg")
    google_sheet_id = Column(String(200), default="1nZ_B6HBDjTDcLey5x1784b2o8r0nKweafWVUY8JW0wg")
    auto_sync_google_sheet = Column(Boolean, default=True)
    google_sheet_sync_interval_minutes = Column(Integer, default=5)
    last_google_sheet_sync_time = Column(DateTime, nullable=True)
    last_google_sheet_sync_status = Column(String(255), nullable=True)
    google_oauth_client_id = Column(String(255), default="58565275888-4juppeh2cdeo6v4tn1qc81e8ngpnevsu.apps.googleusercontent.com")
    
    # Google Drive Webhook & 1-Click Gmail Dispatch Settings (Option 1)
    gdrive_webhook_url = Column(Text, nullable=True, default="")
    gdrive_api_key = Column(String(255), nullable=True, default="SHREEJI_SECRET_KEY_2026")
    gdrive_backup_folder = Column(String(200), default="Shreeji_Healthcare_Backups")
    gdrive_notify_email = Column(String(255), default="shreejiseven@gmail.com")

    # Server Update, Always-On & Performance Configuration
    server_auto_update_enabled = Column(Boolean, default=True)
    server_update_interval_minutes = Column(Integer, default=2)
    server_update_branch = Column(String(50), default="main")
    server_zero_downtime_update = Column(Boolean, default=True)
    server_skip_unchanged_deps = Column(Boolean, default=True)
    server_recycle_mode = Column(String(30), default="memory_or_daily") # off, memory_or_daily, every_30m, every_2h, every_6h, daily_3am
    server_recycle_memory_mb = Column(Integer, default=450)
    server_recycle_time = Column(String(10), default="03:00")
    server_tunnel_mode = Column(String(30), default="auto") # auto, named_tunnel, quick_tunnel
    server_emergency_poll_seconds = Column(Integer, default=8)
    server_dashboard_refresh_seconds = Column(Integer, default=20)
    server_log_max_mb = Column(Integer, default=5)

    updated_at = Column(DateTime, default=datetime.datetime.utcnow, onupdate=datetime.datetime.utcnow)


class PrintJob(Base):
    __tablename__ = "print_jobs"

    id = Column(Integer, primary_key=True, index=True)
    job_number = Column(String(50), unique=True, index=True) # e.g. MRG-2026-000001
    party_id = Column(Integer, ForeignKey("parties.id", ondelete="SET NULL"), nullable=True)
    
    # Snapshots for immutability in print history
    party_name_snap = Column(String(200), nullable=False)
    party_code_snap = Column(String(50), nullable=True)
    party_address_snap = Column(Text, nullable=False)
    party_address_line_2_snap = Column(Text, nullable=True)
    party_address_line_3_snap = Column(Text, nullable=True)
    party_city_snap = Column(String(100), nullable=False)
    party_state_snap = Column(String(100), nullable=False)
    party_mobile_snap = Column(String(50), nullable=True)
    party_gst_snap = Column(String(50), nullable=True)
    
    sender_name_snap = Column(String(200), nullable=False)
    sender_address_snap = Column(Text, nullable=False)
    sender_city_snap = Column(String(100), nullable=False)
    sender_state_snap = Column(String(100), nullable=False)
    sender_mobile_snap = Column(String(50), nullable=False)
    
    parcel_type = Column(String(50), default="Medicine") # Documents, Parcel, Medicine, Box, Other
    total_cases = Column(Integer, default=1)
    total_weight = Column(Float, default=0.0)
    envelope_size = Column(String(50), default="A4")
    orientation = Column(String(20), default="Landscape")
    printer_name = Column(String(100), default="Default System Printer")
    envelopes_per_page = Column(Integer, default=2)
    status = Column(String(30), default="Printed") # Printed, Pending, Failed
    case_breakdown_json = Column(Text, nullable=True) # JSON list of case items with quantities and volumes
    delivery_boy_name = Column(String(100), nullable=True) # Legacy alias
    driver_name = Column(String(100), nullable=True) # Active driver field
    delivery_route = Column(String(100), nullable=True)
    language = Column(String(10), default="en") # en or gu
    template_format = Column(String(50), default="attachment_pdf") # attachment_pdf or marg_grid_22
    created_by = Column(String(100), default="Admin") # User attribution
    
    # Driver Mode & Proof of Delivery (POD) fields
    delivery_status = Column(String(30), default="Pending") # 'Pending', 'Delivered'
    delivered_by = Column(String(100), nullable=True) # User name who delivered the parcel
    pod_signature = Column(Text, nullable=True) # Base64 signature data
    pod_photo = Column(Text, nullable=True) # Base64 photo or image path
    pod_notes = Column(Text, nullable=True) # Receiver name or delivery remarks
    delivered_at = Column(DateTime, nullable=True) # Timestamp when marked delivered
    client_uuid = Column(String(100), nullable=True, unique=True, index=True) # Offline sync idempotency
    
    # Geofence verification fields
    delivered_latitude = Column(Float, nullable=True)
    delivered_longitude = Column(Float, nullable=True)
    distance_from_geofence_meters = Column(Float, nullable=True)
    geofence_verified = Column(Boolean, nullable=True)
    bill_inside = Column(Boolean, default=False)
    
    created_at = Column(DateTime, default=datetime.datetime.utcnow, index=True)
    updated_at = Column(DateTime, default=datetime.datetime.utcnow, onupdate=datetime.datetime.utcnow, index=True)

    # Relationships
    party = relationship("Party", back_populates="print_jobs")
    cases = relationship("PrintCase", back_populates="print_job", cascade="all, delete-orphan", order_by="PrintCase.case_number")


class PrintCase(Base):
    __tablename__ = "print_cases"

    id = Column(Integer, primary_key=True, index=True)
    print_job_id = Column(Integer, ForeignKey("print_jobs.id", ondelete="CASCADE"), nullable=False)
    case_number = Column(Integer, nullable=False) # e.g. 1
    case_total = Column(Integer, nullable=False)  # e.g. 3 -> CASE: 1/3
    weight = Column(Float, default=0.0) # weight in KG
    barcode_value = Column(String(100), nullable=False) # e.g. MRG-2026-000001-C1
    status = Column(String(30), default="Printed")
    created_at = Column(DateTime, default=datetime.datetime.utcnow)

    # Relationship
    print_job = relationship("PrintJob", back_populates="cases")


class ImportJob(Base):
    __tablename__ = "import_jobs"

    id = Column(Integer, primary_key=True, index=True)
    filename = Column(String(255), nullable=False)
    file_size = Column(Integer, default=0)
    sheet_name = Column(String(100), nullable=True)
    total_rows = Column(Integer, default=0)
    imported_rows = Column(Integer, default=0)
    skipped_rows = Column(Integer, default=0)
    duplicate_rows = Column(Integer, default=0)
    error_rows = Column(Integer, default=0)
    status = Column(String(50), default="Completed") # Completed, Partial, Failed
    created_at = Column(DateTime, default=datetime.datetime.utcnow, index=True)

    errors = relationship("ImportErrorLog", back_populates="import_job", cascade="all, delete-orphan")


class ImportErrorLog(Base):
    __tablename__ = "import_error_logs"

    id = Column(Integer, primary_key=True, index=True)
    import_job_id = Column(Integer, ForeignKey("import_jobs.id", ondelete="CASCADE"), nullable=False)
    row_index = Column(Integer, nullable=False)
    party_name = Column(String(200), nullable=True)
    party_code = Column(String(50), nullable=True)
    error_reason = Column(String(255), nullable=False)
    created_at = Column(DateTime, default=datetime.datetime.utcnow)

    import_job = relationship("ImportJob", back_populates="errors")


class Item(Base):
    __tablename__ = "items"

    id = Column(Integer, primary_key=True, index=True)
    item_code = Column(String(100), nullable=True, index=True)
    item_name = Column(String(255), nullable=False, index=True)
    unit = Column(String(50), nullable=True) # e.g. PCS, STRI, SYP, AMP, etc.
    company = Column(String(150), nullable=True, index=True)
    mrp = Column(Float, nullable=True)
    sales_price = Column(Float, nullable=True)
    cost_price = Column(Float, nullable=True)
    stock_qty = Column(Float, default=0.0)
    packing = Column(String(100), nullable=True)
    rack_no = Column(String(50), nullable=True)
    is_active = Column(Boolean, default=True)
    created_at = Column(DateTime, default=datetime.datetime.utcnow)


# ==========================================
# ANTIGRAVITY 2.0 FLEET & LIVE TELEMETRY MODELS
# ==========================================

class Vehicle(Base):
    __tablename__ = "vehicles"

    id = Column(Integer, primary_key=True, index=True)
    vehicle_number = Column(String(50), unique=True, nullable=False, index=True) # e.g. GJ-01-AB-1234
    model = Column(String(100), nullable=False, default="Delivery Van") # e.g. Tata Ace, Hero Splendor
    vehicle_type = Column(String(50), default="truck") # bike, van, truck, auto
    driver_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    driver_name = Column(String(100), nullable=True)
    fuel_type = Column(String(30), default="Diesel") # Petrol, Diesel, CNG, Electric
    fuel_capacity_liters = Column(Float, default=40.0)
    odometer_km = Column(Float, default=0.0)
    status = Column(String(30), default="active", index=True) # active, idle, en_route, maintenance, inactive
    
    # Real-time Telemetry Snapshot
    last_latitude = Column(Float, nullable=True)
    last_longitude = Column(Float, nullable=True)
    last_speed_kmh = Column(Float, default=0.0)
    last_speed_type = Column(String(20), default="measured") # measured or estimated
    last_heading = Column(Float, nullable=True)
    last_battery_pct = Column(Float, nullable=True)
    last_telemetry_at = Column(DateTime, nullable=True)

    created_at = Column(DateTime, default=datetime.datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.datetime.utcnow, onupdate=datetime.datetime.utcnow)

    # Relationships
    driver = relationship("User", foreign_keys=[driver_id])
    trips = relationship("Trip", back_populates="vehicle", cascade="all, delete-orphan")
    fuel_records = relationship("FuelRecord", back_populates="vehicle", cascade="all, delete-orphan")
    maintenance_records = relationship("VehicleMaintenance", back_populates="vehicle", cascade="all, delete-orphan")


class VehicleAssignment(Base):
    __tablename__ = "vehicle_assignments"

    id = Column(Integer, primary_key=True, index=True)
    vehicle_id = Column(Integer, ForeignKey("vehicles.id", ondelete="CASCADE"), nullable=False, index=True)
    driver_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    driver_name = Column(String(100), nullable=True)
    assigned_by = Column(String(100), default="Admin")
    assigned_at = Column(DateTime, default=datetime.datetime.utcnow)
    unassigned_at = Column(DateTime, nullable=True)
    notes = Column(Text, nullable=True)


class Trip(Base):
    __tablename__ = "trips"

    id = Column(Integer, primary_key=True, index=True)
    trip_number = Column(String(50), unique=True, nullable=False, index=True) # e.g. TRIP-2026-0001
    vehicle_id = Column(Integer, ForeignKey("vehicles.id", ondelete="SET NULL"), nullable=True, index=True)
    vehicle_number = Column(String(50), nullable=True)
    driver_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True, index=True)
    driver_name = Column(String(100), nullable=True)
    route_name = Column(String(100), nullable=True)
    status = Column(String(30), default="active", index=True) # active, completed, cancelled
    share_token = Column(String(100), unique=True, nullable=True, index=True) # Public guest access token
    
    start_odometer_km = Column(Float, default=0.0)
    end_odometer_km = Column(Float, nullable=True)
    total_distance_km = Column(Float, default=0.0)
    
    start_latitude = Column(Float, nullable=True)
    start_longitude = Column(Float, nullable=True)
    end_latitude = Column(Float, nullable=True)
    end_longitude = Column(Float, nullable=True)
    
    started_at = Column(DateTime, default=datetime.datetime.utcnow, index=True)
    completed_at = Column(DateTime, nullable=True)
    notes = Column(Text, nullable=True)

    # Relationships
    vehicle = relationship("Vehicle", back_populates="trips")
    stops = relationship("TripStop", back_populates="trip", cascade="all, delete-orphan", order_by="TripStop.sequence_number")
    telemetry = relationship("GPSLocationHistory", back_populates="trip", cascade="all, delete-orphan")


class TripStop(Base):
    __tablename__ = "trip_stops"

    id = Column(Integer, primary_key=True, index=True)
    trip_id = Column(Integer, ForeignKey("trips.id", ondelete="CASCADE"), nullable=False, index=True)
    party_id = Column(Integer, ForeignKey("parties.id", ondelete="SET NULL"), nullable=True)
    party_name = Column(String(200), nullable=False)
    party_code = Column(String(50), nullable=True)
    address = Column(Text, nullable=True)
    latitude = Column(Float, nullable=True)
    longitude = Column(Float, nullable=True)
    sequence_number = Column(Integer, default=1)
    
    status = Column(String(30), default="pending", index=True) # pending, arrived, delivered, failed, skipped
    eta = Column(DateTime, nullable=True)
    arrival_time = Column(DateTime, nullable=True)
    departure_time = Column(DateTime, nullable=True)
    cash_collected = Column(Float, default=0.0)
    payment_mode = Column(String(30), default="credit") # cash, cheque, upi, credit
    cheque_no = Column(String(100), nullable=True)
    cheque_amount = Column(Float, default=0.0)
    upi_amount = Column(Float, default=0.0)
    return_boxes = Column(Integer, default=0)
    receiver_name = Column(String(100), nullable=True)
    pod_signature = Column(Text, nullable=True)
    pod_photo = Column(Text, nullable=True)
    failure_reason = Column(Text, nullable=True)
    notes = Column(Text, nullable=True)

    # Relationship
    trip = relationship("Trip", back_populates="stops")


class GPSLocationHistory(Base):
    __tablename__ = "gps_location_history"

    id = Column(Integer, primary_key=True, index=True)
    driver_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True, index=True)
    driver_name = Column(String(100), nullable=True)
    vehicle_id = Column(Integer, ForeignKey("vehicles.id", ondelete="SET NULL"), nullable=True, index=True)
    trip_id = Column(Integer, ForeignKey("trips.id", ondelete="SET NULL"), nullable=True, index=True)
    
    latitude = Column(Float, nullable=False)
    longitude = Column(Float, nullable=False)
    accuracy = Column(Float, nullable=True)
    speed_kmh = Column(Float, default=0.0)
    speed_type = Column(String(20), default="measured") # measured (GPS hardware) or estimated (distance/time)
    heading = Column(Float, nullable=True)
    battery_pct = Column(Float, nullable=True)
    source = Column(String(50), default="android_gps") # android_gps, web_geolocation, background_service
    timestamp = Column(DateTime, default=datetime.datetime.utcnow, index=True)

    # Relationship
    trip = relationship("Trip", back_populates="telemetry")


class FleetAlert(Base):
    __tablename__ = "fleet_alerts"

    id = Column(Integer, primary_key=True, index=True)
    alert_type = Column(String(50), nullable=False, index=True) # overspeed, idle, route_deviation, low_battery, panic
    severity = Column(String(20), default="warning") # info, warning, critical
    vehicle_id = Column(Integer, ForeignKey("vehicles.id", ondelete="SET NULL"), nullable=True)
    vehicle_number = Column(String(50), nullable=True)
    driver_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    driver_name = Column(String(100), nullable=True)
    trip_id = Column(Integer, ForeignKey("trips.id", ondelete="SET NULL"), nullable=True)
    message = Column(Text, nullable=False)
    latitude = Column(Float, nullable=True)
    longitude = Column(Float, nullable=True)
    speed_kmh = Column(Float, nullable=True)
    resolved = Column(Boolean, default=False, index=True)
    resolved_by = Column(String(100), nullable=True)
    resolved_at = Column(DateTime, nullable=True)
    created_at = Column(DateTime, default=datetime.datetime.utcnow, index=True)


class FuelRecord(Base):
    __tablename__ = "fuel_records"

    id = Column(Integer, primary_key=True, index=True)
    vehicle_id = Column(Integer, ForeignKey("vehicles.id", ondelete="CASCADE"), nullable=False, index=True)
    driver_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    driver_name = Column(String(100), nullable=True)
    fuel_liters = Column(Float, nullable=False)
    cost_total = Column(Float, nullable=False)
    odometer_km = Column(Float, nullable=False)
    fuel_station = Column(String(150), nullable=True)
    bill_number = Column(String(100), nullable=True)
    receipt_photo = Column(Text, nullable=True)
    logged_at = Column(DateTime, default=datetime.datetime.utcnow, index=True)

    vehicle = relationship("Vehicle", back_populates="fuel_records")


class VehicleMaintenance(Base):
    __tablename__ = "vehicle_maintenance"

    id = Column(Integer, primary_key=True, index=True)
    vehicle_id = Column(Integer, ForeignKey("vehicles.id", ondelete="CASCADE"), nullable=False, index=True)
    service_type = Column(String(100), nullable=False) # Oil Change, Brake Inspection, Tire Rotation, General Service
    odometer_km = Column(Float, nullable=False)
    cost = Column(Float, default=0.0)
    service_center = Column(String(150), nullable=True)
    service_date = Column(DateTime, default=datetime.datetime.utcnow)
    next_due_km = Column(Float, nullable=True)
    next_due_date = Column(DateTime, nullable=True)
    notes = Column(Text, nullable=True)

    vehicle = relationship("Vehicle", back_populates="maintenance_records")


