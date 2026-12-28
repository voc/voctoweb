import kotlinx.coroutines.runBlocking
import retrofit2.HttpException
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlin.test.assertTrue

class RestApiTest {
    private val api = Voctoweb.api

    @Test
    fun `lists conferences`() =
        runBlocking<Unit> {
            assertTrue(
                api.conference
                    .list()
                    .conferences
                    .isNotEmpty(),
            )
        }

    @Test
    fun `shows a conference with its lectures`() =
        runBlocking<Unit> {
            val acronym = idFromUrl(Voctoweb.lecture.conferenceUrl)
            val conference = assertNotNull(api.conference.get(acronym))

            assertEquals(acronym, conference.acronym)
            assertTrue(conference.lectures.orEmpty().isNotEmpty())
        }

    @Test
    fun `lists lectures`() =
        runBlocking<Unit> {
            assertTrue(
                api.lecture
                    .list()
                    .lectures
                    .isNotEmpty(),
            )
        }

    @Test
    fun `lists recent lectures`() {
        assertTrue(Voctoweb.recentLectures.isNotEmpty())
    }

    @Test
    fun `lists popular lectures of a year`() =
        runBlocking<Unit> {
            val year =
                Voctoweb.recentLectures
                    .firstNotNullOf { it.date }
                    .take(4)
                    .toInt()

            assertTrue(
                api.lecture
                    .listPopular(year)
                    .lectures
                    .isNotEmpty(),
            )
        }

    @Test
    fun `lists promoted lectures`() {
        // Promotion depends on recent views, so an empty list is valid.
        runBlocking { api.lecture.listPromoted() }
    }

    @Test
    fun `finds a lecture by its title`() =
        runBlocking<Unit> {
            assertTrue(
                api.lecture
                    .search(Voctoweb.lecture.title)
                    .lectures
                    .isNotEmpty(),
            )
        }

    @Test
    fun `shows a lecture by guid`() =
        runBlocking<Unit> {
            val lecture = assertNotNull(api.lecture.get(Voctoweb.lecture.guid))

            assertEquals(Voctoweb.lecture.slug, lecture.slug)
            assertTrue(lecture.resources != null, "The recordings are missing")
        }

    @Test
    fun `shows a lecture by slug`() =
        runBlocking<Unit> {
            val lecture = assertNotNull(api.lecture.get(Voctoweb.lecture.slug))

            assertEquals(Voctoweb.lecture.guid, lecture.guid)
        }

    @Test
    fun `lists and shows recordings`() =
        runBlocking<Unit> {
            val listed =
                api.resource
                    .list()
                    .recordings
                    .first()
            val recording = assertNotNull(api.resource.get(idFromUrl(listed.url)))

            assertEquals(listed.recordingUrl, recording.recordingUrl)
        }

    @Test
    fun `answers 404 for unknown lectures and conferences`() =
        runBlocking<Unit> {
            val lecture =
                assertFailsWith<HttpException> {
                    api.lecture.get("00000000-0000-0000-0000-000000000000")
                }
            assertEquals(404, lecture.code())

            val conference = assertFailsWith<HttpException> { api.conference.get("does-not-exist") }
            assertEquals(404, conference.code())
        }

    private fun idFromUrl(url: String) = url.substringAfterLast('/').removeSuffix(".json")
}
