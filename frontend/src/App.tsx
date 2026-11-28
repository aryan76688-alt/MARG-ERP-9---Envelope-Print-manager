import React, { useState, useEffect, useCallback, Suspense, lazy } from 'react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { MainLayout } from './layouts/MainLayout';
import { Dashboard } from './pages/Dashboard';
import { Login } from './pages/Login';
import { Party } from './types';
import { getAuthToken } from './api/client';
import { MobileApkLayout } from './mobile/MobileApkLayout';
import { MobileHome } from './mobile/MobileHome';
import { useEmergencyReceiver } from './hooks/useEmergencyReceiver';

const Parties = lazy(() => import('./pages/Parties').then(m => ({ default: m.Parties })));
const ImportExcel = lazy(() => import('./pages/ImportExcel').then(m => ({ default: m.ImportExcel })));
const PrintEnvelope = lazy(() => import('./pages/PrintEnvelope').then(m => ({ default: m.PrintEnvelope })));
const DispatchSummary = lazy(() => import('./pages/DispatchSummary').then(m => ({ default: m.DispatchSummary })));
const PrintHistory = lazy(() => import('./pages/PrintHistory').then(m => ({ default: m.PrintHistory })));
const Settings = lazy(() => import('./pages/Settings').then(m => ({ default: m.Settings })));
const Users = lazy(() => import('./pages/Users').then(m => ({ default: m.Users })));
const DriverMode = lazy(() => import('./pages/DriverMode').then(m => ({ default: m.DriverMode })));
const MobilePrint = lazy(() => import('./mobile/MobilePrint').then(m => ({ default: m.MobilePrint })));
const MobileParties = lazy(() => import('./mobile/MobileParties').then(m => ({ default: m.MobileParties })));
const AllPartiesMap = lazy(() => import('./pages/AllPartiesMap').then(m => ({ default: m.AllPartiesMap })));
const StorageManager = lazy(() => import('./pages/StorageManager').then(m => ({ default: m.StorageManager })));
const DeviceControls = lazy(() => import('./pages/DeviceControls').then(m => ({ default: m.DeviceControls })));
const NearestParties = lazy(() => import('./pages/NearestParties').then(m => ({ default: m.NearestParties })));
const RouteOptimizer = lazy(() => import('./pages/RouteOptimizer').then(m => ({ default: m.RouteOptimizer })));
const FleetDashboard = lazy(() => import('./pages/FleetDashboard').then(m => ({ default: m.FleetDashboard })));
const EmergencyCallModal = lazy(() => import('./components/EmergencyCallModal').then(m => ({ default: m.EmergencyCallModal })));
const ReceiverAutoConnectModal = lazy(() => import('./components/ReceiverAutoConnectModal').then(m => ({ default: m.ReceiverAutoConnectModal })));
const NoteCalculator = lazy(() => import('./components/NoteCalculator').then(m => ({ default: m.NoteCalculator })));

const RouteFallback = () => (
  <div className="flex items-center justify-center py-16 text-xs font-bold text-slate-500">
    <div className="w-5 h-5 border-2 border-blue-600 border-t-transparent rounded-full animate-spin mr-2.5" />
    <span>Loading screen...</span>
  </div>
);

const queryClient = new QueryClient();

export const App: React.FC = () => {
  const [isAuthenticated, setIsAuthenticated] = useState<boolean>(() => {
    const token = getAuthToken();
    const storedUser = localStorage.getItem('user');
    if (!token || !storedUser || storedUser === 'undefined' || storedUser === 'null') {
      return false;
    }
    try {
      const u = JSON.parse(storedUser);
      return Boolean(u && (u.username || u.role));
    } catch {
      return false;
    }
  });
  const [currentTab, setCurrentTab] = useState<string>(() => {
    try {
      const urlParams = new URLSearchParams(window.location.search);
      if (urlParams.get('trip_token')) {
        return 'driver';
      }
      const stored = localStorage.getItem('user');
      if (stored && JSON.parse(stored).role === 'driver') {
        return 'driver';
      }
    } catch {}
    const hash = window.location.hash.replace('#', '');
    return hash && hash !== 'login' ? hash : 'dashboard';
  });
  const [historyStack, setHistoryStack] = useState<string[]>(() => {
    try {
      const urlParams = new URLSearchParams(window.location.search);
      if (urlParams.get('trip_token')) {
        return ['driver'];
      }
      const stored = localStorage.getItem('user');
      if (stored && JSON.parse(stored).role === 'driver') {
        return ['driver'];
      }
    } catch {}
    return ['dashboard'];
  });
  const [selectedPartyForPrint, setSelectedPartyForPrint] = useState<Party | null>(null);
  const [reprintJobData, setReprintJobData] = useState<any | null>(null);
  const [selectedPartyForRoute, setSelectedPartyForRoute] = useState<Party | null>(null);
  const [selectedPartiesForRoute, setSelectedPartiesForRoute] = useState<Party[] | null>(null);
  const [openAddPartyModal, setOpenAddPartyModal] = useState<boolean>(false);
  const [emergencyCallerOpen, setEmergencyCallerOpen] = useState<boolean>(false);
  const { incomingCall, isReceivingCall, dismissCall } = useEmergencyReceiver();

  useEffect(() => {
    const handleHashChange = () => {
      if (window.location.hash === '#login') {
        setIsAuthenticated(false);
      }
    };
    window.addEventListener('hashchange', handleHashChange);
    return () => window.removeEventListener('hashchange', handleHashChange);
  }, []);

  const handleLogin = () => {
    setIsAuthenticated(true);
    let targetTab = 'dashboard';
    try {
      const stored = localStorage.getItem('user');
      if (stored && JSON.parse(stored).role === 'driver') {
        targetTab = 'driver';
      }
    } catch {}
    window.location.hash = targetTab;
    setCurrentTab(targetTab);
    setHistoryStack([targetTab]);
  };

  const handleLogout = () => {
    localStorage.removeItem('token');
    localStorage.removeItem('user');
    setIsAuthenticated(false);
    window.location.hash = '#login';
    setCurrentTab('dashboard');
    setHistoryStack(['dashboard']);
  };

  const navigateToTab = (tab: string, state?: any) => {
    const resolvedTab = tab === 'routes' ? 'route-optimizer' : tab;

    if (tab === 'print' && state?.selectedParty) {
      setSelectedPartyForPrint(state.selectedParty);
      setReprintJobData(null);
    } else if (tab === 'print' && state?.reprintJob) {
      const job = state.reprintJob;
      setReprintJobData(job);
      setSelectedPartyForPrint({
        id: job.party_id,
        party_name: job.party_name || job.party_name_snap,
        party_name_gu: job.party_name_gu || job.party?.party_name_gu || null,
        party_code: job.party_code || job.party_code_snap,
        address: job.address || job.party_address_snap,
        address_gu: job.address_gu || job.party?.address_gu || null,
        address_line_2: job.address_line_2 || job.party_address_line_2_snap || null,
        address_line_2_gu: job.address_line_2_gu || job.party?.address_line_2_gu || null,
        address_line_3: job.address_line_3 || job.party_address_line_3_snap || null,
        address_line_3_gu: job.address_line_3_gu || job.party?.address_line_3_gu || null,
        city: job.city || job.party_city_snap,
        city_gu: job.city_gu || job.party?.city_gu || null,
        state: job.state || job.party_state_snap,
        state_gu: job.state_gu || job.party?.state_gu || null,
        mobile_no: job.mobile || job.party_mobile_snap,
        gst_no: job.gst_no || job.party_gst_snap,
      });
    }

    if (resolvedTab === 'route-optimizer') {
      if (state?.selectedParties && state.selectedParties.length > 0) {
        setSelectedPartiesForRoute(state.selectedParties);
        setSelectedPartyForRoute(state.selectedParties[0] || null);
      } else if (state?.selectedParty) {
        setSelectedPartyForRoute(state.selectedParty);
        setSelectedPartiesForRoute([state.selectedParty]);
      }
    }

    if (resolvedTab === 'parties' && state?.openAddModal) {
      setOpenAddPartyModal(true);
    } else {
      setOpenAddPartyModal(false);
    }

    if (resolvedTab === 'driver' && state?.trip_token) {
      try {
        const u = new URL(window.location.href);
        u.searchParams.set('trip_token', state.trip_token);
        window.history.replaceState({ tab: 'driver' }, '', u.toString());
      } catch {}
    }

    if (resolvedTab !== currentTab) {
      setHistoryStack((prev) => [...prev, resolvedTab]);
      window.history.pushState({ tab: resolvedTab }, '', '#' + resolvedTab);
      setCurrentTab(resolvedTab);
    }
  };

  const handleGoBack = useCallback(() => {
    if (historyStack.length > 1) {
      const updated = [...historyStack];
      updated.pop(); // pop current
      const prevTab = updated[updated.length - 1] || 'dashboard';
      setHistoryStack(updated);
      setCurrentTab(prevTab);
    } else if (currentTab !== 'dashboard') {
      setHistoryStack(['dashboard']);
      setCurrentTab('dashboard');
    }
  }, [historyStack, currentTab]);

  // Sync mobile browser / hardware back button via popstate
  useEffect(() => {
    const handlePopState = (e: PopStateEvent) => {
      if (e.state?.tab) {
        setCurrentTab(e.state.tab);
      } else {
        handleGoBack();
      }
    };
    window.addEventListener('popstate', handlePopState);
    return () => window.removeEventListener('popstate', handlePopState);
  }, [handleGoBack]);

  // Global Escape key navigation for desktop
  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        // If a modal is open, let modal close handler take precedence
        const hasOpenModal = document.querySelector('.fixed.z-50, [role="dialog"]');
        if (!hasOpenModal && currentTab !== 'dashboard') {
          e.preventDefault();
          handleGoBack();
        }
      }
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [currentTab, handleGoBack]);

  const tripToken = typeof window !== 'undefined'
    ? new URLSearchParams(window.location.search).get('trip_token')
    : null;

  if (!isAuthenticated && !tripToken) {
    return <Login onLogin={handleLogin} />;
  }

  const isApk = typeof window !== 'undefined' && (
    navigator.userAgent.includes('ShreejiEnvelopeApp') ||
    window.location.search.includes('mode=apk') ||
    (window as any).isAndroidApp === true ||
    (window as any).AndroidBridge !== undefined
  );

  return (
    <QueryClientProvider client={queryClient}>
      {isApk ? (
        <MobileApkLayout
          currentTab={currentTab}
          setCurrentTab={navigateToTab}
          canGoBack={currentTab !== 'dashboard'}
          onGoBack={handleGoBack}
          onLogout={handleLogout}
          onOpenEmergencyCall={() => setEmergencyCallerOpen(true)}
        >
          <Suspense fallback={<RouteFallback />}>
          {currentTab === 'dashboard' && <MobileHome onNavigate={navigateToTab} />}
          {currentTab === 'print' && (
            <MobilePrint
              initialParty={selectedPartyForPrint}
              reprintJob={reprintJobData}
              onNavigate={navigateToTab}
              onJobCreated={() => {
                queryClient.invalidateQueries({ queryKey: ['dashboard'] });
                setReprintJobData(null);
              }}
            />
          )}
          {currentTab === 'parties' && (
            <MobileParties
              onNavigate={navigateToTab}
              initialAddModal={openAddPartyModal}
            />
          )}
          {currentTab === 'nearby' && (
            <NearestParties
              onNavigate={navigateToTab}
              onPrintParty={(party) => navigateToTab('print', { selectedParty: party })}
            />
          )}
          {currentTab === 'route-optimizer' && (
            <RouteOptimizer
              onNavigate={navigateToTab}
              onOpenPrintModal={(party) => navigateToTab('print', { selectedParty: party })}
              initialParty={selectedPartyForRoute}
              initialParties={selectedPartiesForRoute}
            />
          )}
          {currentTab === 'map' && <AllPartiesMap onNavigate={navigateToTab} />}
          {currentTab === 'fleet' && <FleetDashboard onNavigate={navigateToTab} />}
          {currentTab === 'driver' && <DriverMode />}
          {currentTab === 'dispatch' && <DispatchSummary />}
          {currentTab === 'history' && <PrintHistory onNavigate={navigateToTab} />}
          {currentTab === 'import' && <ImportExcel onNavigate={navigateToTab} />}
          {currentTab === 'settings' && <Settings />}
          {currentTab === 'storage' && <StorageManager onNavigate={navigateToTab} />}
          {currentTab === 'devices' && <DeviceControls onNavigate={navigateToTab} />}
          {currentTab === 'calculator' && <div className="p-4"><NoteCalculator /></div>}
          {currentTab === 'users' && <Users />}
          </Suspense>
        </MobileApkLayout>
      ) : (
        <MainLayout 
          currentTab={currentTab} 
          setCurrentTab={navigateToTab}
          canGoBack={currentTab !== 'dashboard'}
          onGoBack={handleGoBack}
          onLogout={handleLogout}
          onOpenEmergencyCall={() => setEmergencyCallerOpen(true)}
        >
          <Suspense fallback={<RouteFallback />}>
          {currentTab === 'dashboard' && <Dashboard onNavigate={navigateToTab} />}
          {currentTab === 'parties' && (
            <Parties onNavigate={navigateToTab} initialAddModal={openAddPartyModal} />
          )}
          {currentTab === 'nearby' && (
            <NearestParties
              onNavigate={navigateToTab}
              onPrintParty={(party) => navigateToTab('print', { selectedParty: party })}
            />
          )}
          {currentTab === 'route-optimizer' && (
            <RouteOptimizer
              onNavigate={navigateToTab}
              onOpenPrintModal={(party) => navigateToTab('print', { selectedParty: party })}
              initialParty={selectedPartyForRoute}
              initialParties={selectedPartiesForRoute}
            />
          )}
          {currentTab === 'map' && <AllPartiesMap onNavigate={navigateToTab} />}
          {currentTab === 'import' && <ImportExcel onNavigate={navigateToTab} />}
          {currentTab === 'print' && (
            <PrintEnvelope 
              initialParty={selectedPartyForPrint} 
              reprintJob={reprintJobData}
              onNavigate={navigateToTab}
              onJobCreated={() => {
                queryClient.invalidateQueries({ queryKey: ['dashboard'] });
                setReprintJobData(null);
              }}
            />
          )}
          {currentTab === 'history' && <PrintHistory onNavigate={navigateToTab} />}
          {currentTab === 'fleet' && <FleetDashboard onNavigate={navigateToTab} />}
          {currentTab === 'driver' && <DriverMode />}
          {currentTab === 'dispatch' && <DispatchSummary />}
          {currentTab === 'calculator' && <div className="p-4 sm:p-6 overflow-y-auto"><NoteCalculator /></div>}
          {currentTab === 'storage' && <StorageManager onNavigate={navigateToTab} />}
          {currentTab === 'devices' && <DeviceControls onNavigate={navigateToTab} />}
          {currentTab === 'users' && <Users />}
          {currentTab === 'settings' && <Settings />}
          </Suspense>
        </MainLayout>
      )}

      {/* Receiver Direct Emergency Auto-Connect Modal (Zero Button Accept Barrier) */}
      <Suspense fallback={null}>
      {isReceivingCall && incomingCall && (
        <ReceiverAutoConnectModal call={incomingCall} onClose={dismissCall} />
      )}

      {/* Caller Emergency Voice/Video Modal (Admin & Super Admin Initiated) */}
      {emergencyCallerOpen && (
        <EmergencyCallModal
          isOpen={emergencyCallerOpen}
          onClose={() => setEmergencyCallerOpen(false)}
          isCaller={true}
        />
      )}
      </Suspense>
    </QueryClientProvider>
  );
};

export default App;
