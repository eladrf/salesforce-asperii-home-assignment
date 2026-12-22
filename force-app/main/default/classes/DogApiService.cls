/**
 * Client for the public Dog API (https://dogapi.dog/docs/api-v2).
 * The base URL lives in the Dog_API named credential, so the class has no hardcoded host.
 *
 * The API follows the JSON:API format, so the response is parsed untyped instead of with
 * wrapper classes. Several of its keys (type, next) are reserved words in Apex.
 */
public with sharing class DogApiService {
    @TestVisible
    private static final String BREEDS_ENDPOINT = 'callout:Dog_API/api/v2/breeds';
    private static final String PAGE_PARAM = EncodingUtil.urlEncode('page[number]', 'UTF-8');
    private static final Integer TIMEOUT_MS = 20000;

    public class DogApiException extends Exception {
    }

    public static DogBreedPage getBreeds(Integer pageNumber) {
        Integer requestedPage = (pageNumber == null || pageNumber < 1) ? 1 : pageNumber;

        HttpRequest request = new HttpRequest();
        request.setEndpoint(BREEDS_ENDPOINT + '?' + PAGE_PARAM + '=' + requestedPage);
        request.setMethod('GET');
        request.setHeader('Accept', 'application/json');
        request.setTimeout(TIMEOUT_MS);

        HttpResponse response = new Http().send(request);
        if (response.getStatusCode() != 200) {
            throw new DogApiException(
                'The Dog API returned an unexpected response (HTTP ' + response.getStatusCode() + ').'
            );
        }
        return parseBreedPage(response.getBody());
    }

    @TestVisible
    private static DogBreedPage parseBreedPage(String body) {
        System.debug('Dog API response: ' + body);
        Map<String, Object> root = (Map<String, Object>) JSON.deserializeUntyped(body);
        System.debug('Dog API root: ' + root);
        DogBreedPage page = new DogBreedPage();

        List<Object> items = (List<Object>) root.get('data');
        if (items != null) {
            for (Object item : items) {
                System.debug('Dog API item: ' + item);
                page.breeds.add(parseBreed((Map<String, Object>) item));
            }
        }

        // The API leaves out "prev" on the first page and "next" and "last" on the last one
        Map<String, Object> pagination = getMap(getMap(root, 'meta'), 'pagination');
        page.currentPage = toInteger(pagination.get('current'), 1);
        page.hasPrevious = pagination.get('prev') != null;
        page.hasNext = pagination.get('next') != null;
        page.lastPage = toInteger(pagination.get('last'), page.currentPage);
        page.totalRecords = toInteger(pagination.get('records'), page.breeds.size());//How many records in the API, not just this page
        
        System.debug('Final page ' + page);

        return page;
    }

    private static DogBreed parseBreed(Map<String, Object> item) {
        System.debug('item ' + item);

        Map<String, Object> attributes = getMap(item, 'attributes');

        System.debug('attributes ' + attributes);

        // ***Using DogBreed.cls
        DogBreed breed = new DogBreed();
        breed.apiId = (String) item.get('id');
        breed.name = (String) attributes.get('name');
        breed.description = (String) attributes.get('description');
        breed.averageLifespan = average(getMap(attributes, 'life'));
        breed.maleAverageWeight = average(getMap(attributes, 'male_weight'));
        breed.femaleAverageWeight = average(getMap(attributes, 'female_weight'));
        breed.hypoallergenic = attributes.get('hypoallergenic') == true;

        System.debug('breed ' + breed);

        return breed;
    }

    /**
     * The API gives ranges ({ "min": 14, "max": 16 }). The average is the middle of the range,
     * or the single value when only one side is filled in.
     */
    @TestVisible
    private static Decimal average(Map<String, Object> range) {
        Decimal minValue = toDecimal(range.get('min'));
        Decimal maxValue = toDecimal(range.get('max'));
        if (minValue == null && maxValue == null) {
            return null;
        }
        if (minValue == null || maxValue == null) {
            return minValue != null ? minValue : maxValue;
        }
        return ((minValue + maxValue) / 2).setScale(1, RoundingMode.HALF_UP);
    }

    // Returns a map for the given key, or an empty map if the key is missing or not a map.
    private static Map<String, Object> getMap(Map<String, Object> source, String key) {
        Object value = source?.get(key);
        return value instanceof Map<String, Object> ? (Map<String, Object>) value : new Map<String, Object>();
    }

    //מחזיר דצימל במקום סוג אחר
    private static Decimal toDecimal(Object value) {
        return value == null ? null : Decimal.valueOf(String.valueOf(value));
    }

    //מחזיר מספר שלם במקום סוג אחר 
    private static Integer toInteger(Object value, Integer fallback) {
        return value == null ? fallback : Integer.valueOf(value);
    }
}