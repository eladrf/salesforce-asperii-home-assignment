import { LightningElement, api } from 'lwc';

/**
 * Footer with Previous and Next buttons. It holds no state of its own: the parent passes the
 * paging info in and handles the "previous" and "next" events.
 */
export default class DogBreedsPagination extends LightningElement {
    @api currentPage = 1;
    @api lastPage = 1;
    @api hasPrevious = false;
    @api hasNext = false;
    // Set while the parent is loading, so the user can't fire a second request
    @api disabled = false;

    get isPreviousDisabled() {
        return this.disabled || !this.hasPrevious;
    }

    get isNextDisabled() {
        return this.disabled || !this.hasNext;
    }

    get pageLabel() {
        return `Page ${this.currentPage} of ${this.lastPage}`;
    }

    handlePrevious() {
        this.dispatchEvent(new CustomEvent('previous'));
    }

    handleNext() {
        this.dispatchEvent(new CustomEvent('next'));
    }
}