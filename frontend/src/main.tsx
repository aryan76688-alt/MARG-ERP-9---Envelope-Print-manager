import React from 'react';
import ReactDOM from 'react-dom/client';
import App from './App';
import './index.css';
import { ErrorBoundary } from './components/ErrorBoundary';

// Defer offline party DB pre-seeding until idle so first paint stays fast
const scheduleIdleSeed = () => {
  import('./offline/db')
    .then(({ ensureInitialPartiesLoaded }) => ensureInitialPartiesLoaded())
    .catch(console.warn);
};
if (typeof window !== 'undefined' && 'requestIdleCallback' in window) {
  (window as any).requestIdleCallback(scheduleIdleSeed, { timeout: 3000 });
} else {
  setTimeout(scheduleIdleSeed, 1500);
}

ReactDOM.createRoot(document.getElementById('root') as HTMLElement).render(
  <React.StrictMode>
    <ErrorBoundary>
      <App />
    </ErrorBoundary>
  </React.StrictMode>,
);
