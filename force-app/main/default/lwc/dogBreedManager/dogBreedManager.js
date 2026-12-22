import { LightningElement } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import LightningConfirm from 'lightning/confirm';//It's a built-in Salesforce component called LightningConfirm.
import getBreedPage from '@salesforce/apex/DogBreedController.getBreedPage';//It's an Apex method that retrieves a page of dog breeds from the Dog API.
import getExistingRecordIds from '@salesforce/apex/DogBreedController.getExistingRecordIds';
import createBreeds from '@salesforce/apex/DogBreedController.createBreeds';
import deleteBreeds from '@salesforce/apex/DogBreedController.deleteBreeds';//Controller

const ACTION = {
    CREATE: 'create',
    DELETE: 'delete',
    VIEW: 'view'
};

const NUMBER_CELL = {
    type: 'number',
    typeAttributes: { maximumFractionDigits: 1 },
    cellAttributes: { alignment: 'left' }
};

// Row actions depend on whether the breed is already saved in the org
function getRowActions(row, doneCallback) {
    if (row.inOrg) {
        doneCallback([
            { label: 'View Record', name: ACTION.VIEW, iconName: 'utility:preview' },
            { label: 'Delete', name: ACTION.DELETE, iconName: 'utility:delete' }
        ]);
    } else {
        doneCallback([{ label: 'Create Record', name: ACTION.CREATE, iconName: 'utility:add' }]);
    }
}

const COLUMNS = [
    { label: 'Breed Name', fieldName: 'name', sortable: true, initialWidth: 190, wrapText: true },
    { label: 'Description', fieldName: 'description', wrapText: true, wrapTextMaxLines: 3 },
    { label: 'Lifespan (yrs)', fieldName: 'averageLifespan', initialWidth: 130, ...NUMBER_CELL },
    { label: 'Male Weight (kg)', fieldName: 'maleAverageWeight', initialWidth: 150, ...NUMBER_CELL },
    { label: 'Female Weight (kg)', fieldName: 'femaleAverageWeight', initialWidth: 160, ...NUMBER_CELL },
    { label: 'Hypoallergenic', fieldName: 'hypoallergenic', type: 'boolean', initialWidth: 125 },
    {
        label: 'In Org',
        fieldName: 'inOrgLabel',
        initialWidth: 110,
        cellAttributes: {
            iconName: { fieldName: 'inOrgIcon' },
            class: { fieldName: 'inOrgClass' }
        }
    },
    { type: 'action', typeAttributes: { rowActions: getRowActions } }
];

export default class DogBreedManager extends NavigationMixin(LightningElement) {
    columns = COLUMNS;

    // Raw breeds of the current API page, before search and sort
    breeds = [];
    // What the datatable actually shows
    tableData = [];
    selectedRowKeys = [];

    currentPage = 1;
    lastPage = 1;
    hasPrevious = false;
    hasNext = false;
    totalRecords = 0;

    searchTerm = '';
    sortedBy = 'name';
    sortDirection = 'asc';

    isLoading = false;
    errorMessage;

    connectedCallback() {
        // Spec: the page always starts from the first page of the API
        this.loadPage(1);
    }

    get hasRows() {
        return this.tableData.length > 0;
    }

    get emptyMessage() {
        return this.searchTerm
            ? `No breeds on this page match "${this.searchTerm}".`
            : 'The API returned no breeds for this page.';
    }

    get summary() {
        const shown = this.tableData.length;//rows shown in the table
        const onPage = this.breeds.length;
        const inOrg = this.breeds.filter((breed) => breed.inOrg).length;
        // When the search term is applied, the table may show fewer rows 
        const visible = shown === onPage ? `${onPage} breeds on this page` : `${shown} of ${onPage} breeds on this page`;
        return `${visible}, ${inOrg} already in the org. ${this.totalRecords} breeds in the API.`;
    }

    get selectedRows() {
        const keys = new Set(this.selectedRowKeys);
        //rows from the tableData based on the selectedRowKeys(apiId).
        return this.tableData.filter((row) => keys.has(row.apiId)); // Data of the table 
    }

    get rowsToCreate() {
        return this.selectedRows.filter((row) => !row.inOrg);
    }

    get rowsToDelete() {
        return this.selectedRows.filter((row) => row.inOrg);
    }

    get createSelectedLabel() {
        return `Create Selected (${this.rowsToCreate.length})`;
    }

    get deleteSelectedLabel() {
        return `Delete Selected (${this.rowsToDelete.length})`;
    }

    get isCreateSelectedDisabled() {
        return this.isLoading || this.rowsToCreate.length === 0;
    }

    get isDeleteSelectedDisabled() {
        return this.isLoading || this.rowsToDelete.length === 0;
    }

    //Goes to controller!
    async loadPage(pageNumber) {
        this.isLoading = true;
        this.errorMessage = undefined;
        try {
            //Controller
            const page = await getBreedPage({ pageNumber });
            this.currentPage = page.currentPage;
            this.lastPage = page.lastPage;
            this.hasPrevious = page.hasPrevious;
            this.hasNext = page.hasNext;
            this.totalRecords = page.totalRecords;
            this.breeds = page.breeds.map((breed) => this.decorate(breed));
            this.selectedRowKeys = [];
            this.refreshTable();
        } catch (error) {
            this.errorMessage = reduceError(error);
            this.showToast('Could not load breeds', this.errorMessage, 'error');
        } finally {
            this.isLoading = false;
        }
    }

    // Re-checks which breeds exist in the org after a create or delete, without calling the API again
    async refreshExistingRecords() {
        //תפעיל אותה בעצמך על כל פריט" toPayload.
        const recordIds = await getExistingRecordIds({ breeds: this.breeds.map(toPayload) });
        this.breeds = this.breeds.map((breed) => this.decorate({ ...breed, recordId: recordIds[breed.apiId] }));
        this.refreshTable();
    }

    decorate(breed) {
        const inOrg = Boolean(breed.recordId);
        return {
            ...breed,
            inOrg,
            inOrgLabel: inOrg ? 'Yes' : 'No',
            inOrgIcon: inOrg ? 'utility:success' : '',
            inOrgClass: inOrg ? 'slds-text-color_success' : 'slds-text-color_weak'
        };
    }

    // Applies the search term and the current sort to the breeds of this page
    refreshTable() {
        const term = this.searchTerm.trim().toLowerCase();
        const filtered = term
            ? this.breeds.filter((breed) => (breed.name || '').toLowerCase().includes(term))
            : [...this.breeds];

        const direction = this.sortDirection === 'asc' ? 1 : -1;
        filtered.sort((a, b) => direction * (a.name || '').localeCompare(b.name || ''));
        this.tableData = filtered;
    }

    handlePrevious() {
        this.loadPage(this.currentPage - 1);
    }

    handleNext() {
        this.loadPage(this.currentPage + 1);
    }

    handleSearch(event) {
        this.searchTerm = event.target.value || '';
        this.refreshTable();
    }

    handleSort(event) {
        this.sortedBy = event.detail.fieldName;
        this.sortDirection = event.detail.sortDirection;
        this.refreshTable();
    }

    handleRowSelection(event) {
        this.selectedRowKeys = event.detail.selectedRows.map((row) => row.apiId);
    }

    handleRowAction(event) {
        const { action, row } = event.detail;
        switch (action.name) {
            case ACTION.VIEW:
                this.navigateToRecord(row.recordId);
                break;
            case ACTION.CREATE:
                this.createRecords([row]);
                break;
            case ACTION.DELETE:
                this.confirmAndDelete([row]);
                break;
            default:
        }
    }

    handleCreateSelected() {
        this.confirmAndCreate(this.rowsToCreate);
    }

    handleDeleteSelected() {
        this.confirmAndDelete(this.rowsToDelete);
    }

    navigateToRecord(recordId) {
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId, objectApiName: 'Dog_Breed__c', actionName: 'view' }
        });
    }

    async confirmAndCreate(rows) {
        const confirmed = await LightningConfirm.open({
            label: rows.length === 1 ? 'Create dog breed' : 'Create dog breeds',
            message: `${pluralize(rows.length)} will be created in the org. Continue?`,
            theme: 'default'
        });
        if (confirmed) {
            await this.createRecords(rows);
        }
    }

    async confirmAndDelete(rows) {
        const confirmed = await LightningConfirm.open({
            label: rows.length === 1 ? 'Delete dog breed' : 'Delete dog breeds',
            message:
                rows.length === 1
                    ? `"${rows[0].name}" will be deleted from the org. Continue?`
                    : `${pluralize(rows.length)} will be deleted from the org. Continue?`,
            theme: 'warning'
        });
        if (confirmed) {
            await this.deleteRecords(rows);
        }
    }

    createRecords(rows) {
        return this.runDml(
            () => createBreeds({ breeds: rows.map(toPayload) }), // ***Invoke Apex Controller method to create breeds in Salesforce org
            (count) => (rows.length === 1 ? `"${rows[0].name}" was created.` : `${pluralize(count)} created.`),
            'Create failed'
        );
    }

    deleteRecords(rows) {
        return this.runDml(
            () => deleteBreeds({ recordIds: rows.map((row) => row.recordId) }),//send only the reordIds
            (count) => (rows.length === 1 ? `"${rows[0].name}" was deleted.` : `${pluralize(count)} deleted.`),
            'Delete failed'
        );
    }

    // Shared flow for every create or delete: spinner, Apex call, toast, then refresh the table
    async runDml(apexCall, successMessage, errorTitle) {
        this.isLoading = true;
        try {
            const count = await apexCall();
            this.showToast('Success', successMessage(count), 'success');
        } catch (error) {
            this.showToast(errorTitle, reduceError(error), 'error');
        }
        try {
            this.selectedRowKeys = [];//Clears the selected rows, the table data stays  
            await this.refreshExistingRecords();
        } catch (error) {
            this.showToast('Could not refresh the table', reduceError(error), 'error');
        } finally {
            this.isLoading = false;
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}

// Only the fields Apex needs, so the decorated UI fields are not sent to the server
function toPayload(breed) {
    return {
        apiId: breed.apiId,
        name: breed.name,
        description: breed.description,
        averageLifespan: breed.averageLifespan,
        maleAverageWeight: breed.maleAverageWeight,
        femaleAverageWeight: breed.femaleAverageWeight,
        hypoallergenic: breed.hypoallergenic
    };
}

function pluralize(count) {
    return count === 1 ? '1 breed' : `${count} breeds`;
}

function reduceError(error) {
    if (Array.isArray(error?.body)) {
        return error.body.map((item) => item.message).join(', ');
    }
    return error?.body?.message || error?.message || 'Unknown error';
}