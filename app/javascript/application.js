import { Popover, Tooltip } from 'bootstrap';
import './travel_banner';
import './schedule';
import './monthly_report';

document.addEventListener('DOMContentLoaded', () => {
  document.querySelectorAll('[data-bs-toggle="popover"], .has-popover').forEach(el => new Popover(el));
  document.querySelectorAll('[data-bs-toggle="tooltip"], .has-tooltip').forEach(el => new Tooltip(el));
});
