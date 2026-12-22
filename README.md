# Asperii Home Assignment: Dog Breeds and Dog Adoption

Salesforce DX project for the Asperii Senior Salesforce Developer home assignment.

Part 1 manages dog breeds from the public [Dog API](https://dogapi.dog/docs/api-v2) with Apex and Lightning Web Components.
Part 2 (dog adoption) is built with configuration only and its metadata lives in the same project.

## Part 1: Dog breeds from an external API

### What's in the org

| Component | Type | Purpose |
| --- | --- | --- |
| `Dog_Breed__c` | Custom object | Breed Name, Description, Average Lifespan, Male / Female Average Weight, Hypoallergenic |
| `Dog_Breed__c.Dog_API_Id__c` | External Id (unique) | Links a record to its breed in the API, used for matching and upsert |
| `Dog_API` | Named + External Credential | Base URL of the API, so no endpoint is hardcoded in Apex |
| `DogApiService` | Apex | Callout and JSON parsing |
| `DogBreedController` | Apex | Methods called by the LWC: load a page, create, delete, refresh |
| `DogBreed`, `DogBreedPage` | Apex | Data shapes shared between Apex and the LWC |
| `dogBreedManager` | LWC | The page: table, search, row actions, bulk actions |
| `dogBreedsPagination` | LWC | Footer with Previous and Next |
| `Breed_Catalog` | Lightning tab | Hosts `dogBreedManager` |
| `Dog_Adoption` | Lightning app | Groups the tabs of both parts |
| `Dog_Breed_Manager` | Permission set | Object, field, tab, Apex and credential access |

### How it works

1. When the page opens it always loads page 1 of `/api/v2/breeds`.
2. `DogApiService` turns each API breed into a `DogBreed`. The API returns ranges (`min` / `max`), so the averages are the middle of the range. If only one side of a range is filled in, that value is used.
3. `DogBreedController` checks which breeds already exist in the org. A breed is matched by its API id first, and by name as a fallback, so breeds that were added by hand without an API id are still recognized.
4. The table shows an **In Org** column and the row actions change with it:
   * In the org: **View Record** and **Delete**
   * Not in the org: **Create Record**
5. After every create or delete the component asks Apex again which breeds exist (without calling the API again) and updates the table in place, so there is no need to refresh the page.
6. The footer component only receives the paging info and fires `previous` / `next` events. The parent loads the new page. Each page replaces the previous data set.

### Bonuses

* **Bulk create / delete.** Select rows and use **Create Selected (n)** or **Delete Selected (n)**. The buttons show how many records will be affected, and a confirmation dialog repeats the count before anything is saved.
* **Search.** Filters the current page by breed name. It works together with the sort on Breed Name.

### Design notes

* **Security.** Controllers are `with sharing`, the query uses `WITH USER_MODE` and DML runs with `AccessLevel.USER_MODE`, so object and field permissions of the running user are enforced.
* **No duplicates.** Creates are an upsert on `Dog_API_Id__c`. A double click or an outdated table updates the existing record instead of creating a second one.
* **One request per page.** The callout and the existence check happen in a single Apex call. After an action only the existence check runs again.
* **Errors.** API and DML errors reach the LWC as `AuraHandledException` with a readable message and are shown in a toast.
* **Feedback.** A spinner covers the table while the API loads or an action runs, and the Previous / Next buttons are disabled during that time.

### Tests

`DogApiServiceTest` and `DogBreedControllerTest` use `DogApiMock` instead of a real callout. The controller tests run as a Standard User with the `Dog_Breed_Manager` permission set, so they also prove the permission set is complete.

Coverage at the time of writing: `DogApiService` 100%, `DogBreed` 100%, `DogBreedPage` 100%, `DogBreedController` 94%.

## Part 2: Dog adoption (configuration only)

No Apex and no LWC in this part. Everything is objects, formulas, flows, an approval process and permission sets.

### Data model

| Object | Fields | Notes |
| --- | --- | --- |
| `Shelter_Dog__c` | Name, Breed (lookup to Dog Breed), Age, Sex, Status, Expected Weight, Hypoallergenic, Breed Name | Expected Weight, Hypoallergenic and Breed Name are formulas taken from the breed |
| `Adopter__c` | Name, Phone, Has a Yard, Dog Allergy in the Family, Phone Key | Phone Key is a unique, normalized copy of the phone |
| `Adoption_Request__c` | Adopter, Dog, Status, Rejection Reason, Dog Expected Weight, Adopter Has a Yard | Master detail to the dog, auto number `AR-0000` |

**Expected Weight** is a formula: `CASE(Sex__c, "Male", Breed__r.Male_Average_Weight__c, "Female", Breed__r.Female_Average_Weight__c, NULL)`. It is never typed in and it always follows the breed. When the breed has no weight for that sex the result is blank, and a blank weight always sends the request to approval.

**Unique phone.** The `Adopter Before Save` flow strips spaces, dashes, dots, brackets and `+` from the phone and stores the result in `Phone_Key__c`. If another adopter already has that key, the save is blocked with a clear message on the Phone field. `Phone_Key__c` is also marked unique in the database, so two saves at the same moment can't get around the flow either. This works for every way an adopter is saved: the wizard, the record page, Data Loader or the API.

### Adoption Wizard (screen flow `Adoption_Wizard`)

Runs from the **Adoption Wizard** tab in the **Dog Adoption** app.

| Step | Screen | What happens |
| --- | --- | --- |
| 1 | Find Adopter | The volunteer types the phone. The search uses the same normalization, so `052-555 0101` finds `0525550101`. |
| 1 | Adopter Details | Existing adopter: the name and answers are filled in and can be updated. New adopter: the volunteer fills in the details. Both answer Has a yard and Dog allergy. |
| 2 | Choose a Dog | Data table with Name, Breed, Age, Sex, Expected Weight and Hypoallergenic, single selection. Only Available dogs. With an allergy only hypoallergenic breeds. If nothing matches, a message is shown and the screen has no Next button. |
| 3 | Summary | Adopter and dog details. A note warns when the request is going to need approval. **Submit Request** saves everything. |

Step 1 uses two screens because the details screen depends on the search result. Both are titled "Step 1 of 3".

**What happens on submit**

1. The dog is read again. If another volunteer took it in the meantime, the wizard says so, saves nothing and goes back to the dog list.
2. The adopter is created or updated.
3. Approval is needed when the expected weight is **over** 25 kg and the adopter has no yard, or when the expected weight is blank. Exactly 25 kg does not need approval.
4. No approval needed: the request is created as **Approved** and the dog becomes **Adopted**.
5. Approval needed: the request is created as **Pending Approval**, the dog becomes **Adoption in Progress** (so the wizard stops showing it) and the request is submitted to the `Coordinator_Approval` process.
6. Every save has a fault path that runs **Roll Back Records** and shows an error screen. Nothing is saved before Submit, so a failure never leaves partial data.

The flow runs in system mode. That is what lets volunteers save adopters and requests through the wizard while their permission set only gives read access.

### Coordinator approval

| Component | What it does |
| --- | --- |
| `Coordinator_Approval` approval process | Entry: Status is Pending Approval. One step assigned to the coordinator. Approve sets the request to Approved, Reject sets it to Rejected. The record is locked while pending. |
| `Adoption Request After Save` flow | When a request moves out of Pending Approval: Approved makes the dog Adopted, Rejected returns it to Available. Same transaction as the approval. |
| `Adoption Request Before Save` flow | When a request becomes Rejected it copies the coordinator's rejection comment into **Rejection Reason**. If no comment was written, the rejection is blocked with a message asking for a reason. |

The coordinator works from the bell notification, the **Items to Approve** list on the home page, or the Approval History related list on the request.

Two notes on choices made here:
* The approver is a specific user (the coordinator) and not a queue. A detail object in a master detail relationship has no owner, so it can't be assigned to a queue.
* The dog's status is updated by a flow rather than by an approval field update. Cross object field updates in an approval process can't be deployed through the Metadata API, and the flow keeps the dog logic in one place.

### Users and permissions

| Permission set | For | Access |
| --- | --- | --- |
| `Dog_Breed_Manager` | Coordinator | Full access to breeds and the Breed Catalog page (Part 1) |
| `Adoption_Coordinator` | Coordinator (System Administrator) | Full access to dogs, adopters and requests, runs the wizard |
| `Adoption_Volunteer` | Volunteer | Read only on breeds, dogs, adopters and requests. Runs the wizard. |

The volunteer gets no create or edit permission on any object. Because of that:
* adopters and requests are created and updated only through the wizard (system mode),
* dogs and breeds can't be created, edited or deleted,
* a dog's or a request's status can only change through the wizard or the approval process.

Status fields are also read only on all page layouts.

### Sample data

`scripts/apex/sample-data.apex` loads the breeds from the Dog API (through the Part 1 classes) and creates 8 available dogs:

| Dog | Breed | Sex | Expected Weight | Hypoallergenic | Why it's there |
| --- | --- | --- | --- | --- | --- |
| Rex | Akita | Male | 47.5 | No | Over 25 kg |
| Luna | Akita | Female | 42.5 | No | Over 25 kg |
| Bear | Alaskan Malamute | Male | 36.5 | No | Over 25 kg |
| Charlie | Irish Water Spaniel | Male | 28.5 | Yes | Over 25 kg and hypoallergenic |
| Max | Basset Hound | Male | 26 | No | Only the male of this breed is over 25 kg |
| Daisy | Basset Hound | Female | 23.5 | No | Female of the same breed, under 25 kg |
| Bella | Bichon Frise | Female | 6.5 | Yes | Small, hypoallergenic |
| Milo | Affenpinscher | Male | 5 | Yes | Small, hypoallergenic |

Breeds in the org: Affenpinscher, Bichon Frise and Irish Water Spaniel are hypoallergenic. Akita and Alaskan Malamute are over 25 kg for both sexes. Basset Hound and Irish Water Spaniel are over 25 kg only for males. Afghan Hound has a male average of exactly 25 kg, which is handy to show the boundary.

### Scenarios to demo

| Adopter | Dog | Expected result |
| --- | --- | --- |
| No yard | Rex, Luna, Bear, Charlie or Max | Pending Approval, dog Adoption in Progress |
| Has a yard | Any dog | Approved, dog Adopted |
| No yard | Daisy, Bella or Milo | Approved, dog Adopted |
| Dog allergy | | Only Bella, Charlie and Milo are offered |
| Same phone typed differently | | Existing adopter found, answers updated |
| Coordinator rejects without a comment | | Blocked, a reason is required |
| Coordinator rejects with a comment | | Rejected, reason saved, dog back to Available |

## Setup

```bash
sf org login web --alias asperii --set-default
sf project deploy start --source-dir force-app --test-level RunLocalTests
sf org assign permset --name Dog_Breed_Manager --name Adoption_Coordinator
sf apex run --file scripts/apex/sample-data.apex
sf org open --path /lightning/n/Adoption_Wizard
```

The approver in `Coordinator_Approval` is set to the coordinator's username. When deploying to another org, change it in `approvalProcesses/Adoption_Request__c.Coordinator_Approval.approvalProcess-meta.xml`.

For the volunteer, create a user with the **Minimum Access - Salesforce** profile and assign the `Adoption_Volunteer` permission set. In the demo org this user is `volunteer.asperii.xr0c1@dogadoption.demo` (Volunteer Asperii).

Open the **Dog Adoption** app from the App Launcher.

The app icon is the `DogPaw` content asset. The same paw is used by the `Dog_Adoption` theme (Setup, Themes and Branding). The theme also sets the brand color `#0B5CAB`. A theme can't be activated through deployment, so after deploying activate it by hand. It is an SLDS 1 theme, so activating it turns off SLDS 2 for the whole org. In the demo org it is active.

> If a new version of a component doesn't show up after a deploy, turn off *Enable secure and persistent browser caching* in Setup > Session Settings. This is only needed in a development org.
